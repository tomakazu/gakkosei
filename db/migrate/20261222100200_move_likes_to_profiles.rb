# Likes belong to a profile, not to the login account.
# Same backfill strategy as MoveVideosToProfiles: add nullable, copy, enforce NOT NULL, drop old.
#
# No separate index on profile_id: the unique [profile_id, video_id] index starts
# with profile_id, so Postgres already uses it for "likes of this profile".
class MoveLikesToProfiles < ActiveRecord::Migration[7.1]
  def up
    add_reference :likes, :profile, foreign_key: true, index: false

    execute <<~SQL
      UPDATE likes l
      SET profile_id = p.id
      FROM profiles p
      WHERE p.user_id = l.user_id
    SQL

    change_column_null :likes, :profile_id, false

    remove_index :likes, [:user_id, :video_id]
    remove_reference :likes, :user, foreign_key: true, index: true

    add_index :likes, [:profile_id, :video_id], unique: true
  end

  def down
    add_reference :likes, :user, foreign_key: true, index: true

    execute <<~SQL
      UPDATE likes l
      SET user_id = p.user_id
      FROM profiles p
      WHERE p.id = l.profile_id
    SQL

    change_column_null :likes, :user_id, false

    remove_index :likes, [:profile_id, :video_id]
    remove_reference :likes, :profile, foreign_key: true, index: false

    add_index :likes, [:user_id, :video_id], unique: true
  end
end
