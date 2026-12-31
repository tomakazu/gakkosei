require "rails_helper"

RSpec.describe Like, type: :model do
  describe "associations" do
    it { should belong_to(:profile) }
    it { should belong_to(:likeable).counter_cache(true) }
  end

  describe "validations" do
    subject { create(:like) }

    it do
      should validate_uniqueness_of(:profile_id)
        .scoped_to(:likeable_type, :likeable_id)
        .with_message("has already liked this")
    end
  end

  describe "database unique index" do
    it "blocks a duplicate even when validations are skipped" do
      like = create(:like)
      duplicate = build(:like, profile: like.profile, likeable: like.likeable)

      expect { duplicate.save!(validate: false) }
        .to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe "counter cache" do
    let(:video) { create(:video) }

    it "adds 1 to likes_count when a like is created" do
      expect { create(:like, likeable: video) }
        .to change { video.reload.likes_count }.from(0).to(1)
    end

    it "takes 1 away from likes_count when a like is destroyed" do
      like = create(:like, likeable: video)

      expect { like.destroy }
        .to change { video.reload.likes_count }.from(1).to(0)
    end
  end
end