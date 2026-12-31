class CreateComments < ActiveRecord::Migration[7.1]
  def change
    create_table :comments do |t|
      t.references :video, null: false, foreign_key: true
      t.references :profile, null: false, foreign_key: true
      t.text :body
      t.integer :likes_count, default: 0, null: false
      t.integer :replies_count, default: 0, null: false
      t.references :parent, null: true, foreign_key: { to_table: :comments }
      t.timestamps
    end
  end
end
