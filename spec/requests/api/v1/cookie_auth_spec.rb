require "rails_helper"

RSpec.describe "Cookie authentication", type: :request do
  let(:user)     { create(:user, password: "password123") }
  let!(:profile) { create(:profile, user: user) }
  let(:video)    { create(:video) }
  let(:origin)   { Rails.configuration.x.frontend_origins.first }
  let(:evil)     { "https://evil.example" }

  # Afterwards, the test's cookie jar holds the auth cookie, like a browser would.
  def log_in
    post "/api/v1/login", params: { email: user.email, password: "password123" }, as: :json
    expect(response).to have_http_status(:ok)
  end

  def auth_set_cookie
    Array(response.headers["Set-Cookie"]).flat_map { |c| c.split("\n") }.find { |c| c.start_with?("auth_token=") }
  end

  describe "setting the cookie" do
    it "login sets it to the returned token, with safe attributes" do
      log_in

      expect(cookies["auth_token"]).to eq(response.parsed_body["token"])
      expect(auth_set_cookie).to match(/; path=\//i).and match(/; httponly/i).and match(/; samesite=lax/i)
      expect(auth_set_cookie).not_to match(/; (secure|domain)/i)
    end

    it "expires together with the token" do
      log_in

      token_expiry = JsonWebToken.decode(response.parsed_body["token"])[:exp]
      expect(Time.parse(auth_set_cookie[/expires=([^;]+)/i, 1]).to_i).to eq(token_expiry)
    end

    it "login returns the user" do
      log_in

      expect(response.parsed_body["user"]).to include(
        "id" => user.id, "username" => profile.username, "profile_id" => profile.id, "profile" => profile.id
      )
    end

    it "login works for a user without a profile" do
      create(:user, email: "new@example.com", password: "password123")
      post "/api/v1/login", params: { email: "new@example.com", password: "password123" }, as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["user"]).to include("username" => nil, "profile_id" => nil)
    end

    it "signup sets it too" do
      post "/api/v1/signup", params: { email: "new@example.com", password: "password123" }, as: :json

      expect(response).to have_http_status(:created)
      expect(cookies["auth_token"]).to eq(response.parsed_body["token"])
    end

    it "a failed login does not set it" do
      post "/api/v1/login", params: { email: user.email, password: "wrong" }, as: :json
      expect(auth_set_cookie).to be_nil
    end

    it "is Secure in production" do
      https! # Rails never sends Secure cookies over plain http
      allow(Rails.env).to receive(:production?).and_return(true)
      log_in
      expect(auth_set_cookie).to match(/; secure/i)
    end

    it "uses COOKIE_DOMAIN when setting and when deleting" do
      stub_env("COOKIE_DOMAIN" => ".example.com")
      log_in
      expect(auth_set_cookie).to match(/; domain=\.?example\.com/i)

      delete "/api/v1/logout", headers: { "Origin" => origin }
      expect(auth_set_cookie).to match(/; domain=\.?example\.com/i)
      expect(cookies["auth_token"]).to be_blank
    end
  end

  describe "GET /api/v1/me" do
    let(:expected) { { "user" => { "id" => user.id, "username" => profile.username, "profile_id" => profile.id } } }

    it "accepts the cookie alone" do
      log_in
      get "/api/v1/me"
      expect(response.parsed_body).to eq(expected)
    end

    it "accepts the Bearer header alone" do
      get "/api/v1/me", headers: auth_headers(user)
      expect(response.parsed_body).to eq(expected)
    end

    it "prefers the Bearer header over the cookie" do
      log_in
      other = create(:user)
      get "/api/v1/me", headers: auth_headers(other)
      expect(response.parsed_body.dig("user", "id")).to eq(other.id)
    end

    it "falls back to the cookie when the Bearer token is invalid" do
      log_in
      get "/api/v1/me", headers: { "Authorization" => "Bearer expired-or-garbage" }
      expect(response.parsed_body).to eq(expected)
    end

    it "returns 401 with neither, or with an invalid cookie" do
      get "/api/v1/me"
      expect(response).to have_http_status(:unauthorized)

      cookies["auth_token"] = "garbage"
      get "/api/v1/me"
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "liked_by_me" do
    before { create(:like, profile: profile, likeable: video) }

    it "is true for the cookie's user, in show and in the list" do
      log_in

      get "/api/v1/videos/#{video.id}"
      expect(response.parsed_body["liked_by_me"]).to be(true)

      get "/api/v1/videos"
      expect(response.parsed_body.sole["liked_by_me"]).to be(true)
    end

    it "is false for guests" do
      get "/api/v1/videos/#{video.id}"
      expect(response.parsed_body["liked_by_me"]).to be(false)

      get "/api/v1/videos"
      expect(response.parsed_body.sole["liked_by_me"]).to be(false)
    end
  end

  describe "CORS preflight" do
    def preflight(from)
      process :options, "/api/v1/videos/#{video.id}/like",
              headers: { "Origin" => from, "Access-Control-Request-Method" => "DELETE" }
    end

    it "allows the frontend, with credentials" do
      preflight(origin)
      expect(response.headers["Access-Control-Allow-Origin"]).to eq(origin)
      expect(response.headers["Access-Control-Allow-Credentials"]).to eq("true")
      expect(response.headers["Access-Control-Allow-Methods"]).to include("DELETE")
    end

    it "does not allow other origins" do
      preflight(evil)
      expect(response.headers["Access-Control-Allow-Origin"]).to be_nil
    end
  end

  describe "CSRF protection" do
    let(:path) { "/api/v1/videos/#{video.id}/like" }

    it "allows a cookie write from the frontend" do
      log_in
      post path, headers: { "Origin" => origin }
      expect(response).to have_http_status(:ok)
    end

    it "refuses a cookie write from a foreign, null or missing origin" do
      log_in

      [{ "Origin" => evil }, { "Origin" => "null" }, {}].each do |headers|
        expect { post path, headers: headers }.not_to change(Like, :count)
        expect(response).to have_http_status(:forbidden)
      end
    end

    it "still applies when an invalid Bearer header is sent along" do
      log_in
      post path, headers: { "Origin" => evil, "Authorization" => "Bearer garbage" }
      expect(response).to have_http_status(:forbidden)
    end

    it "does not apply to Bearer writes" do
      post path, headers: auth_headers(user).merge("Origin" => evil)
      expect(response).to have_http_status(:ok)
    end
  end

  describe "DELETE /api/v1/logout" do
    it "clears the cookie" do
      log_in
      delete "/api/v1/logout", headers: { "Origin" => origin }

      expect(response).to have_http_status(:no_content)
      expect(auth_set_cookie).to match(/expires=Thu, 01 Jan 1970/i)

      get "/api/v1/me"
      expect(response).to have_http_status(:unauthorized)
    end

    it "refuses a foreign origin and keeps the cookie" do
      log_in
      delete "/api/v1/logout", headers: { "Origin" => evil }

      expect(response).to have_http_status(:forbidden)
      get "/api/v1/me"
      expect(response).to have_http_status(:ok)
    end

    it "clears an expired cookie" do
      cookies["auth_token"] = JsonWebToken.encode({ user_id: user.id }, 1.minute.ago)
      delete "/api/v1/logout", headers: { "Origin" => origin }

      expect(response).to have_http_status(:no_content)
      expect(cookies["auth_token"]).to be_blank
    end
  end
end
