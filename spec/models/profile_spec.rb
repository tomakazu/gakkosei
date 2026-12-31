require "rails_helper"

RSpec.describe Profile, type: :model do
  subject { build(:profile) }

  describe "associations" do
    it { is_expected.to belong_to(:user) }
    it { is_expected.to have_many(:videos).dependent(:destroy) }
    it { is_expected.to have_many(:likes).dependent(:destroy) }
    it { is_expected.to have_many(:liked_videos).through(:likes).source(:likeable) }
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:username) }
    it { is_expected.to validate_presence_of(:first_name) }
    it { is_expected.to validate_presence_of(:last_name) }
    it { is_expected.to validate_length_of(:description).is_at_most(1000) }

    describe "username" do
      it { is_expected.to allow_value("rishabh_m", "r.malhotra", "abc").for(:username) }
      it { is_expected.not_to allow_value("ab", "has space", "emoji🎬", "a" * 31).for(:username) }

      it "is unique regardless of case" do
        create(:profile, username: "Naruto")
        expect(build(:profile, username: "naruto")).not_to be_valid
      end

      it "is unique at the database level regardless of case" do
        create(:profile, username: "Naruto")
        duplicate = build(:profile, username: "NARUTO")
        expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
      end

      it "rejects reserved names" do
        profile = build(:profile, username: "Admin")
        expect(profile).not_to be_valid
        expect(profile.errors[:username]).to include("is reserved")
      end
    end

    describe "mobile_number" do
      it "is optional" do
        expect(build(:profile, mobile_number: nil)).to be_valid
      end

      it "treats blank as nil so many profiles can have no number" do
        create(:profile, mobile_number: "")
        expect(build(:profile, mobile_number: "  ")).to be_valid
      end

      it "strips spaces, dashes and brackets" do
        expect(build(:profile, mobile_number: "+91 (98765) 43-210").mobile_number).to eq("+919876543210")
      end

      it "must be in international format" do
        expect(build(:profile, mobile_number: "9876543210")).not_to be_valid
      end

      it "must be unique" do
        create(:profile, mobile_number: "+919876543210")
        expect(build(:profile, mobile_number: "+91 98765 43210")).not_to be_valid
      end
    end

    describe "country_code" do
      it "is optional" do
        expect(build(:profile, country_code: nil)).to be_valid
      end

      it "is upcased and blank becomes nil" do
        expect(build(:profile, country_code: " in ").country_code).to eq("IN")
        expect(build(:profile, country_code: "").country_code).to be_nil
      end

      it "must be a country from config/countries.yml" do
        profile = build(:profile, country_code: "ZZ")
        expect(profile).not_to be_valid
        expect(profile.errors[:country_code]).to include("is not a valid country")
      end

      it "accepts every code in config/countries.yml, including NO (Norway, not YAML false)" do
        expect(Profile::COUNTRY_CODES.size).to eq(249)
        expect(Profile::COUNTRY_CODES).to include("IN", "NO")
        expect(Profile::COUNTRY_CODES).to all(match(/\A[A-Z]{2}\z/))
      end
    end

    describe "dob" do
      it "is optional" do
        expect(build(:profile, dob: nil)).to be_valid
      end

      it "can't be in the future" do
        expect(build(:profile, dob: 1.day.from_now.to_date)).not_to be_valid
      end

      it "requires the minimum age" do
        expect(build(:profile, dob: 12.years.ago.to_date)).not_to be_valid
        expect(build(:profile, dob: 13.years.ago.to_date)).to be_valid
      end
    end

    describe "avatar" do
      it "rejects non-image files" do
        profile = build(:profile)
        profile.avatar.attach(io: StringIO.new("x"), filename: "a.txt", content_type: "text/plain")
        expect(profile).not_to be_valid
        expect(profile.errors[:avatar]).to include("must be a JPEG, PNG or WebP")
      end
    end
  end

  describe "database constraints" do
    it "allows only one profile per user" do
      profile = create(:profile)
      duplicate = build(:profile, user: profile.user)
      expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe "enums" do
    it do
      is_expected.to define_enum_for(:visibility)
        .with_values(public_profile: 0, private_profile: 1)
    end

    it "is public by default" do
      expect(Profile.new.visibility).to eq("public_profile")
    end
  end

  describe "#name" do
    it "uses display_name when set" do
      expect(build(:profile, display_name: "Gakkosei Cooking").name).to eq("Gakkosei Cooking")
    end

    it "falls back to first and last name" do
      expect(build(:profile, display_name: nil, first_name: "Rishabh", last_name: "Malhotra").name)
        .to eq("Rishabh Malhotra")
    end
  end

  describe "mobile verification" do
    it "is reset when the number changes" do
      profile = create(:profile, mobile_number: "+919876543210", mobile_verified_at: Time.current)
      profile.update!(mobile_number: "+919876543211")
      expect(profile.reload.mobile_verified_at).to be_nil
    end
  end

  describe "counter cache" do
    it "counts videos" do
      profile = create(:profile)
      expect { create(:video, profile: profile) }.to change { profile.reload.videos_count }.by(1)
    end
  end
end
