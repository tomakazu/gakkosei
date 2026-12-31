require "rails_helper"

RSpec.describe Comment, type: :model do
  describe "associations" do
    it { should belong_to(:video) }
    it { should belong_to(:profile) }
    it { should belong_to(:parent).class_name("Comment").optional.counter_cache(:replies_count) }
    it do
      should have_many(:replies)
        .class_name("Comment")
        .with_foreign_key(:parent_id)
        .inverse_of(:parent)
        .dependent(:destroy)
    end
    it { should have_many(:likes).dependent(:destroy) }
  end

  describe "replies" do
    let(:comment) { create(:comment) }

    it "is a top-level comment when it has no parent" do
      expect(comment.parent).to be_nil
    end

    it "links a reply to its parent in both directions" do
      reply = create(:comment, :reply, parent: comment)

      expect(reply.parent).to eq(comment)
      expect(comment.replies).to contain_exactly(reply)
    end

    it "points a built reply back at the same parent object" do
      reply = comment.replies.build(body: "Agreed")

      expect(reply.parent).to equal(comment)
    end

    it "deletes replies (and their replies) when the parent is deleted" do
      reply = create(:comment, :reply, parent: comment)
      create(:comment, :reply, parent: reply)

      expect { comment.destroy }.to change(Comment, :count).by(-3)
    end
  end

  describe "replies_count counter cache" do
    let(:comment) { create(:comment) }

    it "adds 1 to replies_count when a reply is created" do
      expect { create(:comment, :reply, parent: comment) }
        .to change { comment.reload.replies_count }.from(0).to(1)
    end

    it "takes 1 away from replies_count when a reply is deleted" do
      reply = create(:comment, :reply, parent: comment)

      expect { reply.destroy }
        .to change { comment.reload.replies_count }.from(1).to(0)
    end

    it "counts only direct replies, not replies to replies" do
      reply = create(:comment, :reply, parent: comment)
      create(:comment, :reply, parent: reply)

      expect(comment.reload.replies_count).to eq(1)
      expect(reply.reload.replies_count).to eq(1)
    end
  end

  describe "likes" do
    let(:comment) { create(:comment) }

    it "adds 1 to likes_count when the comment is liked" do
      expect { create(:like, likeable: comment) }
        .to change { comment.reload.likes_count }.from(0).to(1)
    end

    it "takes 1 away from likes_count when a like is removed" do
      like = create(:like, likeable: comment)

      expect { like.destroy }
        .to change { comment.reload.likes_count }.from(1).to(0)
    end

    it "deletes its likes when the comment is deleted" do
      create(:like, likeable: comment)

      expect { comment.destroy }.to change(Like, :count).by(-1)
    end

    it "blocks the same profile from liking the same comment twice in the database" do
      like = create(:like, likeable: comment)
      duplicate = build(:like, profile: like.profile, likeable: comment)

      expect { duplicate.save!(validate: false) }
        .to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "lets one profile like both a comment and a video" do
      profile = create(:profile)
      video = create(:video)
      create(:like, profile: profile, likeable: comment)

      expect { create(:like, profile: profile, likeable: video) }
        .to change(Like, :count).by(1)
    end
  end
end
