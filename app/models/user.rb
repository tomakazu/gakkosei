class User < ApplicationRecord
  has_secure_password

  # Profiles are created in a separate step after signup, so a user may not have one yet.
  has_one :profile, dependent: :destroy

  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 8 }, if: -> { new_record? || !password.nil? }
end
