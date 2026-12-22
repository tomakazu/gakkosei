FactoryBot.define do
  factory :user do
    sequence(:email) { |n| "user#{n}@example.com" }
    password { "password123" }

    trait :with_profile do
      after(:create) { |user| create(:profile, user: user) }
    end
  end
end
