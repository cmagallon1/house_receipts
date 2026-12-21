FactoryBot.define do
  factory :estate do
    user
    price { Faker::Number.decimal(l_digits: 4, r_digits: 2) }
    description { Faker::Lorem.sentence }
    address { association :address, estate: instance, strategy: :build }
  end
end
