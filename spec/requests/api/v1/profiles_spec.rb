require "rails_helper"

RSpec.describe "Api::V1::Profiles", type: :request do
  let(:user)    { create(:user) }
  let(:headers) { auth_headers(user) }
  let(:params) do
    { username: "rishabh_m", first_name: "Rishabh", last_name: "Malhotra",
      country_code: "in", mobile_number: "+91 98765 43210" }
  end

  def json
    JSON.parse(response.body)
  end

  describe "POST /api/v1/profiles" do
    it "creates the current user's profile from top-level JSON keys" do
      expect {
        post "/api/v1/profiles", params: params, headers: headers, as: :json
      }.to change(Profile, :count).by(1)

      expect(response).to have_http_status(:created)
      expect(user.reload.profile.username).to eq("rishabh_m")
      expect(json).to include(
        "username" => "rishabh_m", "name" => "Rishabh Malhotra",
        "country_code" => "IN", "mobile_number" => "+919876543210"
      )
    end

    it "ignores a user_id in the body and always uses the logged-in user" do
      other = create(:user)
      post "/api/v1/profiles", params: params.merge(user_id: other.id), headers: headers, as: :json

      expect(user.reload.profile).to be_present
      expect(other.reload.profile).to be_nil
    end

    it "returns validation errors" do
      post "/api/v1/profiles", params: params.merge(first_name: ""), headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["errors"]).to include("First name can't be blank")
    end

    it "refuses a second profile and keeps the first one" do
      existing = create(:profile, user: user)

      expect {
        post "/api/v1/profiles", params: params, headers: headers, as: :json
      }.not_to change(Profile, :count)

      expect(response).to have_http_status(:conflict)
      expect(user.reload.profile).to eq(existing)
    end

    it "requires a login" do
      post "/api/v1/profiles", params: params, as: :json
      expect(response).to have_http_status(:unauthorized)
    end
  end
end
