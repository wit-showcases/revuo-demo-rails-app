class Project < ApplicationRecord
  belongs_to :user

  has_many :tasks, dependent: :destroy

  validates :name, presence: true
  validates :status, inclusion: { in: %w[active archived completed] }

  scope :active, -> { where(status: "active") }
  scope :recent, -> { order(created_at: :desc).limit(10) }

  def completion_percentage
    return 0 if tasks.empty?

    completed = tasks.where(status: "done").count
    (completed.to_f / tasks.count * 100).round(1)
  end
end
