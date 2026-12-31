class Profile < ApplicationRecord
  USERNAME_FORMAT = /\A[a-zA-Z0-9_.]{3,30}\z/
  RESERVED_USERNAMES = %w[
    admin administrator api app auth help login logout me new
    profile profiles root settings signup support system video videos www
  ].freeze
  E164_FORMAT = /\A\+[1-9]\d{7,14}\z/ # e.g. +919876543210
  MINIMUM_AGE = 13
  IMAGE_TYPES = %w[image/jpeg image/png image/webp].freeze
  MAX_IMAGE_SIZE = 5.megabytes
  # ISO 3166-1 alpha-2 codes ("IN") from config/countries.yml, loaded once at boot.
  COUNTRY_CODES = YAML.load_file(Rails.root.join("config/countries.yml")).map { |country| country.fetch("code") }.freeze

  belongs_to :user

  has_many :videos, dependent: :destroy
  has_many :likes, dependent: :destroy
  has_many :comments, dependent: :destroy
  has_many :liked_videos, through: :likes, source: :likeable, source_type: "Video"
  has_many :liked_comments, through: :likes, source: :likeable, source_type: "Comment"

  has_one_attached :avatar
  has_one_attached :banner

  enum :visibility, { public_profile: 0, private_profile: 1 }, default: :public_profile

  normalizes :username, with: ->(value) { value.strip }
  # "+91 98765-43210" -> "+919876543210"; "" -> nil so blank numbers don't collide on the unique index.
  normalizes :mobile_number, with: ->(value) { value.gsub(/[\s\-()]/, "").presence }
  normalizes :country_code, with: ->(value) { value.strip.upcase.presence }

  validates :username, presence: true,
                       uniqueness: { case_sensitive: false },
                       format: { with: USERNAME_FORMAT, message: "must be 3-30 letters, numbers, underscores or dots" }
  validates :first_name, :last_name, presence: true, length: { maximum: 50 }
  validates :display_name, length: { maximum: 50 }
  validates :description, length: { maximum: 1000 }
  validates :mobile_number, uniqueness: true,
                            format: { with: E164_FORMAT, message: "must be in international format, e.g. +919876543210" },
                            allow_nil: true
  validates :country_code, inclusion: { in: COUNTRY_CODES, message: "is not a valid country" }, allow_nil: true

  validate :username_not_reserved
  validate :old_enough
  validate :avatar_is_valid_image
  validate :banner_is_valid_image

  # A new number has not been verified yet.
  before_update :reset_mobile_verification, if: :will_save_change_to_mobile_number?

  # The name shown in the UI: a channel name if set, otherwise the person's real name.
  def name
    display_name.presence || "#{first_name} #{last_name}"
  end

  def mobile_verified?
    mobile_verified_at.present?
  end

  private

  def username_not_reserved
    return if username.blank?

    errors.add(:username, "is reserved") if RESERVED_USERNAMES.include?(username.downcase)
  end

  def old_enough
    return if dob.blank?

    if dob > Date.current
      errors.add(:dob, "can't be in the future")
    elsif dob > MINIMUM_AGE.years.ago.to_date
      errors.add(:dob, "you must be at least #{MINIMUM_AGE} years old")
    end
  end

  def avatar_is_valid_image
    validate_image(:avatar)
  end

  def banner_is_valid_image
    validate_image(:banner)
  end

  def validate_image(name)
    attachment = public_send(name)
    return unless attachment.attached?

    errors.add(name, "must be a JPEG, PNG or WebP") unless attachment.content_type.in?(IMAGE_TYPES)
    errors.add(name, "must be smaller than 5 MB") if attachment.byte_size > MAX_IMAGE_SIZE
  end

  def reset_mobile_verification
    self.mobile_verified_at = nil
  end
end
