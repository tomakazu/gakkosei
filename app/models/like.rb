class Like < ApplicationRecord
  belongs_to :profile
  belongs_to :video, counter_cache: true

  validates :profile_id, uniqueness: { scope: :video_id, message: "has already liked this video" }
end
