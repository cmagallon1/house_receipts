FactoryBot.define do
  factory :receipt do
    contract
    expedition_date { Date.current }
    amount { Faker::Number.decimal(l_digits: 4, r_digits: 2) }
    notes { Faker::Lorem.sentence }
  end
end
