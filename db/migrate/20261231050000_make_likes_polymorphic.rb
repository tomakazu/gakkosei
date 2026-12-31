# Likes can now point at a Video or a Comment.
# Existing rows are all video likes, so backfill them as likeable_type = 'Video'.
class MakeLikesPolymorphic < ActiveRecord::Migration[7.1]
  def up
    add_reference :likes, :likeable, polymorphic: true, index: true

    execute <<~SQL
      UPDATE likes SET likeable_type = 'Video', likeable_id = video_id
    SQL

    change_column_null :likes, :likeable_type, false
    change_column_null :likes, :likeable_id, false

    remove_index :likes, [:profile_id, :video_id]
    remove_reference :likes, :video, foreign_key: true, index: true

    add_index :likes, [:profile_id, :likeable_type, :likeable_id], unique: true,
              name: "index_likes_on_profile_and_likeable"
  end

  def down
    # Comment likes have no place in the old video-only table.
    execute "DELETE FROM likes WHERE likeable_type <> 'Video'"

    add_reference :likes, :video, foreign_key: true, index: true

    execute <<~SQL
      UPDATE likes SET video_id = likeable_id
    SQL

    change_column_null :likes, :video_id, false

    remove_index :likes, name: "index_likes_on_profile_and_likeable"
    remove_reference :likes, :likeable, polymorphic: true, index: true

    add_index :likes, [:profile_id, :video_id], unique: true
  end
end
