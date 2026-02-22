class AddContactFieldsToLocations < ActiveRecord::Migration[7.2]
  def change
    add_column :locations, :phone, :string
    add_column :locations, :website, :string
    add_column :locations, :email, :string
    add_column :locations, :hours, :string
    add_column :locations, :description, :string
    add_column :locations, :social_links, :text
    add_column :locations, :features, :text
    add_column :locations, :prices, :text
  end
end
