class Comment < ApplicationRecord
  belongs_to :video
  belongs_to :profile
  belongs_to :parent, class_name: "Comment", optional: true, counter_cache: :replies_count
  has_many :replies, class_name: "Comment", foreign_key: :parent_id,
                     inverse_of: :parent, dependent: :destroy

  has_many :likes, as: :likeable, dependent: :destroy
end
