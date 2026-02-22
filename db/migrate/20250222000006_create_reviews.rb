class CreateReviews < ActiveRecord::Migration[7.2]
  def change
    create_table :reviews do |t|
      t.references :user, null: false, foreign_key: true
      t.references :location, null: false, foreign_key: true
      t.text :text, null: false
      t.integer :rating, null: false
      t.string :sentiment # positive, neutral, negative
      t.text :ai_response
      t.datetime :ai_responded_at
      t.string :appeal_status
      t.text :appeal_reason
      t.string :author_name
      t.datetime :reviewed_at
      t.string :external_id

      t.timestamps
    end

    add_index :reviews, :location_id unless index_exists?(:reviews, :location_id)
    add_index :reviews, :sentiment unless index_exists?(:reviews, :sentiment)
    add_index :reviews, :rating unless index_exists?(:reviews, :rating)
    add_index :reviews, :external_id unless index_exists?(:reviews, :external_id)
    add_index :reviews, :created_at unless index_exists?(:reviews, :created_at)
  end
end
