require "rails_helper"

RSpec.describe "Api::V1::Likes", type: :request do
  let(:user)          { create(:user) }
  let!(:profile)      { create(:profile, user: user) }
  let(:other_profile) { create(:profile) }
  let(:headers)       { auth_headers(user) }

  def json
    JSON.parse(response.body)
  end

  # The same like/unlike behaviour for anything likeable.
  # Each caller sets `likeable` (the record) and `path` (its like URL).
  shared_examples "a likeable endpoint" do
    describe "POST" do
      it "likes it" do
        post path, headers: headers

        expect(response).to have_http_status(:ok)
        expect(json).to eq("liked" => true, "likes_count" => 1)
      end

      it "is idempotent: liking twice still means one like" do
        post path, headers: headers

        expect {
          post path, headers: headers
        }.not_to change(Like, :count)

        expect(response).to have_http_status(:ok)
        expect(json).to eq("liked" => true, "likes_count" => 1)
      end

      it "returns 401 without a token" do
        post path

        expect(response).to have_http_status(:unauthorized)
      end
    end

    describe "DELETE" do
      it "unlikes it" do
        create(:like, profile: profile, likeable: likeable)

        delete path, headers: headers

        expect(response).to have_http_status(:ok)
        expect(json).to eq("liked" => false, "likes_count" => 0)
      end

      it "is idempotent: unliking something you never liked is fine" do
        delete path, headers: headers

        expect(response).to have_http_status(:ok)
        expect(json).to eq("liked" => false, "likes_count" => 0)
      end

      it "only removes YOUR like, not other people's" do
        create(:like, profile: other_profile, likeable: likeable)
        create(:like, profile: profile,       likeable: likeable)

        delete path, headers: headers

        expect(json).to eq("liked" => false, "likes_count" => 1)
      end
    end
  end

  describe "/api/v1/videos/:video_id/like" do
    let(:likeable) { create(:video, profile: other_profile) }
    let(:path)     { "/api/v1/videos/#{likeable.id}/like" }

    it_behaves_like "a likeable endpoint"

    it "returns 404 for someone else's private video, and creates nothing" do
      secret = create(:video, :private, profile: other_profile)

      expect {
        post "/api/v1/videos/#{secret.id}/like", headers: headers
      }.not_to change(Like, :count)

      expect(response).to have_http_status(:not_found)
      expect(json).to eq("error" => "Video not found")
    end

    it "lets you like your own private video" do
      mine = create(:video, :private, profile: profile)

      post "/api/v1/videos/#{mine.id}/like", headers: headers

      expect(response).to have_http_status(:ok)
      expect(json["liked"]).to eq(true)
    end

    it "returns 404 for a video that doesn't exist" do
      post "/api/v1/videos/999999/like", headers: headers

      expect(response).to have_http_status(:not_found)
      expect(json).to eq("error" => "Video not found")
    end

    it "lets guests see the feed" do
      create(:video, profile: other_profile, title: "Public one")

      get "/api/v1/videos"

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.first["liked_by_me"]).to eq(false)
    end
  end

  describe "/api/v1/comments/:comment_id/like" do
    let(:video)    { create(:video, profile: other_profile) }
    let(:likeable) { create(:comment, video: video, profile: other_profile) }
    let(:path)     { "/api/v1/comments/#{likeable.id}/like" }

    it_behaves_like "a likeable endpoint"

    it "counts comment likes separately from the video's likes" do
      post path, headers: headers

      expect(likeable.reload.likes_count).to eq(1)
      expect(video.reload.likes_count).to eq(0)
    end

    it "likes a reply the same way as a top-level comment" do
      reply = create(:comment, :reply, parent: likeable)

      post "/api/v1/comments/#{reply.id}/like", headers: headers

      expect(response).to have_http_status(:ok)
      expect(json).to eq("liked" => true, "likes_count" => 1)
    end

    it "returns 404 for a comment on someone else's private video, and creates nothing" do
      secret = create(:comment, video: create(:video, :private, profile: other_profile))

      expect {
        post "/api/v1/comments/#{secret.id}/like", headers: headers
      }.not_to change(Like, :count)

      expect(response).to have_http_status(:not_found)
      expect(json).to eq("error" => "Comment not found")
    end

    it "lets you like a comment on your own private video" do
      mine = create(:comment, video: create(:video, :private, profile: profile))

      post "/api/v1/comments/#{mine.id}/like", headers: headers

      expect(response).to have_http_status(:ok)
      expect(json["liked"]).to eq(true)
    end

    it "returns 404 for a comment that doesn't exist" do
      post "/api/v1/comments/999999/like", headers: headers

      expect(response).to have_http_status(:not_found)
      expect(json).to eq("error" => "Comment not found")
    end
  end
end
