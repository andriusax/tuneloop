class CreateUsers < ActiveRecord::Migration[8.0]
  def change
    create_table :users do |t|
      t.string :spotify_id, null: false
      t.string :email
      t.string :display_name
      t.string :image_url
      t.string :access_token, null: false
      t.string :refresh_token
      t.datetime :token_expires_at
      t.integer :followers_count, default: 0
      t.string :country
      t.string :product

      t.timestamps
    end

    add_index :users, :spotify_id, unique: true
  end
end
