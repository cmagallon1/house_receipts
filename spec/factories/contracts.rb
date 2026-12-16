FactoryBot.define do
  factory :contract do
    estate
    occupier_name { Faker::Name.name }
    start_date { Date.current }
    finish_date { 1.year.from_now.to_date }
    payment_day { rand(1..28) }
  end
end
