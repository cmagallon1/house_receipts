class Receipt < ApplicationRecord
  belongs_to :contract

  before_validation :fill_amount_in_words, if: :amount_changed?

  validates :amount, presence: true

  validates :amount, money: true, allow_blank: true

  validates :notes, length: { minimum: 2, maximum: 100_000 }, allow_blank: true

  validates :expedition_date, valid_date: true

  normalizes :notes, with: ->(value) { value.presence || "" }, apply_to_nil: true

  # NOTE: For now it only supports mexican pesos
  def build_amount_in_words
    return if amount.blank?

    pesos, cents = (amount * 100).round.divmod(100)
    words = I18n.with_locale(:es) { pesos.to_words(unit: :peso) }
    "#{words} #{format("%02d", cents)}/100 M.N"
  end

  private

  def fill_amount_in_words
    self.amount_in_words = build_amount_in_words
  end
end
