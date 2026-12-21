FactoryBot.define do
  factory :user do
    name { Faker::Name.name }
    password_digest { 'password123' }
    email_address { Faker::Internet.email }
  end
end
