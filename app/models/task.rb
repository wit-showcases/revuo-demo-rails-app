class Task < ApplicationRecord
  belongs_to :project
  belongs_to :assignee, class_name: "User", optional: true

  validates :title, presence: true
  validates :status, inclusion: { in: %w[todo in_progress review done] }
  validates :priority, inclusion: { in: %w[low medium high critical] }

  scope :by_priority, -> { order(Arel.sql("CASE priority WHEN 'critical' THEN 0 WHEN 'high' THEN 1 WHEN 'medium' THEN 2 WHEN 'low' THEN 3 END")) }
  scope :overdue, -> { where("due_date < ?", Date.current).where.not(status: "done") }

  def overdue?
    due_date.present? && due_date < Date.current && status != "done"
  end

  def days_until_due
    return nil unless due_date.present?

    (due_date - Date.current).to_i
  end
end
