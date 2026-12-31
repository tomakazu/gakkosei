class Like < ApplicationRecord
  belongs_to :profile
  belongs_to :likeable, polymorphic: true, counter_cache: true

  validates :profile_id, uniqueness: { scope: [:likeable_type, :likeable_id], message: "has already liked this" }
end
