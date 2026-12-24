class RemoveGuidFromGuests < ActiveRecord::Migration[7.2]
  def change
    remove_column :guests, :guid, :string
  end
end
