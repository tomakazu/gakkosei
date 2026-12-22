class CreateProfiles < ActiveRecord::Migration[7.1]
  def up
    enable_extension "citext" unless extension_enabled?("citext")

    create_table :profiles do |t|
      t.references :user, null: false, foreign_key: true, index: { unique: true }

      t.citext   :username,     null: false
      t.string   :first_name,   null: false
      t.string   :last_name,    null: false
      t.string   :display_name
      t.text     :description
      t.date     :dob
      # ISO 3166-1 alpha-2 code ("IN"), checked against config/countries.yml.
      t.string   :country_code, limit: 2

      t.string   :mobile_number
      t.datetime :mobile_verified_at

      t.integer  :visibility,        null: false, default: 0
      t.integer  :videos_count,      null: false, default: 0
      t.integer  :subscribers_count, null: false, default: 0

      t.timestamps
    end

    add_index :profiles, :username, unique: true
    # Postgres allows many NULLs in a unique index, which makes mobile_number optional but unique.
    add_index :profiles, :mobile_number, unique: true
    add_index :profiles, :country_code

    backfill_profiles_from_users

    remove_column :users, :username
    remove_column :users, :display_name
    remove_column :users, :avatar_url
    remove_column :users, :bio
  end

  def down
    add_column :users, :username,     :string
    add_column :users, :display_name, :string
    add_column :users, :avatar_url,   :string
    add_column :users, :bio,          :text

    execute <<~SQL
      UPDATE users u
      SET username     = p.username,
          display_name = p.display_name,
          bio          = p.description
      FROM profiles p
      WHERE p.user_id = u.id
    SQL

    drop_table :profiles
    # citext stays enabled: dropping it would break anything else that uses it.
  end

  private

  def backfill_profiles_from_users
    execute <<~'SQL'
      WITH source AS (
        SELECT
          u.id                                                  AS user_id,
          COALESCE(NULLIF(BTRIM(u.username), ''), 'user_' || u.id) AS base_username,
          NULLIF(BTRIM(u.display_name), '')                     AS display_name,
          u.bio                                                 AS description,
          u.created_at                                          AS created_at
        FROM users u
        WHERE NOT EXISTS (SELECT 1 FROM profiles p WHERE p.user_id = u.id)
      ),
      ranked AS (
        SELECT
          source.*,
          ROW_NUMBER() OVER (PARTITION BY LOWER(base_username) ORDER BY user_id) AS rn
        FROM source
      )
      INSERT INTO profiles
        (user_id, username, first_name, last_name, display_name, description, created_at, updated_at)
      SELECT
        user_id,
        CASE WHEN rn = 1 THEN base_username ELSE base_username || '_' || user_id END,
        COALESCE(SPLIT_PART(display_name, ' ', 1), 'Unknown'),
        COALESCE(NULLIF(REGEXP_REPLACE(display_name, '^\S+\s*', ''), ''), 'Unknown'),
        display_name,
        description,
        created_at,
        NOW()
      FROM ranked
    SQL
  end
end
