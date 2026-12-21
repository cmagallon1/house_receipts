FactoryBot.define do
  factory :contract do
    estate
    occupier_name { Faker::Name.name }
    start_date { Date.current }
    finish_date { 1.year.from_now.to_date }
    payment_day { rand(1..28) }

    trait :sequential do
      sequence(:start_date) { |n| Date.new(2000, 1, 1).next_month(n) }
      finish_date { start_date + 1.week }
    end
  end
end
