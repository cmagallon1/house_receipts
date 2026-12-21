class CreateReceipts < ActiveRecord::Migration[8.1]
  def change
    create_table :receipts do |t|
      t.references :contract, null: false, foreign_key: true
      t.date :expedition_date, null: false
      t.decimal :amount, null: false, precision: 10, scale: 2
      t.string :amount_in_words, null: false
      t.text :notes, null: false, default: ""

      t.index :expedition_date

      t.timestamps
    end
  end
end
