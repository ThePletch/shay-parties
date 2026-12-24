# frozen_string_literal: true

class RemoveUserIdFromPolls < ActiveRecord::Migration[7.2]
  def change
    remove_reference :polls, :user, index: true
  end
end
