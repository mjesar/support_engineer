class CreatePolicyChunks < ActiveRecord::Migration[8.1]
  def change
    create_table :policy_chunks do |t|
      t.string :source, null: false
      t.string :heading, null: false
      t.text :content, null: false
      t.vector :embedding, null: false, limit: 768

      t.timestamps
    end
  end
end
