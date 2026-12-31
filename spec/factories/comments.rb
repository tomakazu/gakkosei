FactoryBot.define do
  factory :comment do
    video
    profile
    body { "Great video, thanks for sharing!" }

    trait :reply do
      parent { association :comment }
      video { parent.video }
    end
  end
end
