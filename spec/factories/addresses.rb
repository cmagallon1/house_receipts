FactoryBot.define do
  factory :address do
    estate
    street { Faker::Address.street_address }
    city { Faker::Address.city }
    postal_code { Faker::Number.number(digits: 5).to_s }
  end
end
