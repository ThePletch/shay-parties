# frozen_string_literal: true

class AddPublicTokenToEvents < ActiveRecord::Migration[7.2]
  class MigrationEvent < ActiveRecord::Base
    self.table_name = "events"
  end

  def up
    add_column :events, :public_token, :string

    MigrationEvent.reset_column_information
    MigrationEvent.find_each do |event|
      event.update_columns(public_token: unique_public_token)
    end

    change_column_null :events, :public_token, false
    add_index :events, :public_token, unique: true
  end

  def down
    remove_index :events, :public_token
    remove_column :events, :public_token
  end

  private

  def unique_public_token
    loop do
      token = SecureRandom.urlsafe_base64(16)
      break token unless MigrationEvent.exists?(public_token: token)
    end
  end
end
