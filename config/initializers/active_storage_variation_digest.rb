# frozen_string_literal: true

Rails.application.config.to_prepare do
  unless ActiveStorage::Variation.ancestors.include?(ActiveStorage::VariationDigest)
    ActiveStorage::Variation.prepend(ActiveStorage::VariationDigest)
  end
end
