class CreateAddresses < ActiveRecord::Migration[8.1]
  def change
    create_table :addresses do |t|
      t.string :street, null: false
      t.string :city, null: false
      t.string :country, null: false, default: 'MX'
      t.string :postal_code, null: false
      t.references :estate, null: false, foreign_key: true, index: { unique: true }

      t.timestamps
    end
  end
end
