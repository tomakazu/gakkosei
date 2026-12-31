FactoryBot.define do
  factory :like do
    profile
    association :likeable, factory: :video
  end
end
