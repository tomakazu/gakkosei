FactoryBot.define do
  factory :profile do
    user
    sequence(:username) { |n| "user#{n}" }
    first_name { "Test" }
    last_name { "User" }
  end
end
