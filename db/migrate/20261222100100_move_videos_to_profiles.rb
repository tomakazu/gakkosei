# Videos belong to a profile (the "channel"), not to the login account.
#
# Backfill strategy:
#   1. Add profile_id as NULLABLE so existing rows don't violate the constraint.
#   2. Copy user_id -> profile_id through profiles.user_id (one profile per user).
#   3. Only then make it NOT NULL. If any video was left unmapped, this step
#      fails and the whole migration rolls back, so no data is lost.
#   4. Drop user_id and seed the new videos_count counter cache.
class MoveVideosToProfiles < ActiveRecord::Migration[7.1]
  def up
    add_reference :videos, :profile, foreign_key: true, index: true

    execute <<~SQL
      UPDATE videos v
      SET profile_id = p.id
      FROM profiles p
      WHERE p.user_id = v.user_id
    SQL

    change_column_null :videos, :profile_id, false
    remove_reference :videos, :user, foreign_key: true, index: true

    execute <<~SQL
      UPDATE profiles p
      SET videos_count = (SELECT COUNT(*) FROM videos v WHERE v.profile_id = p.id)
    SQL
  end

  def down
    add_reference :videos, :user, foreign_key: true, index: true

    execute <<~SQL
      UPDATE videos v
      SET user_id = p.user_id
      FROM profiles p
      WHERE p.id = v.profile_id
    SQL

    change_column_null :videos, :user_id, false
    remove_reference :videos, :profile, foreign_key: true, index: true
  end
end
