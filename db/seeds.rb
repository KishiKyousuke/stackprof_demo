# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).

puts "Seeding database..."

# Clear existing data
Comment.delete_all
Post.delete_all
User.delete_all

# Create 50 users
puts "Creating 50 users..."
users = 50.times.map do |i|
  User.create!(
    name: "User #{i + 1}",
    email: "user#{i + 1}@example.com"
  )
end

# Create 500 posts
puts "Creating 500 posts..."
posts = 500.times.map do |i|
  Post.create!(
    title: "Post Title #{i + 1}",
    slug: "post-#{SecureRandom.hex(8)}",
    body: "This is the body of post #{i + 1}. It contains many words about various topics including technology, science, culture, and history. The post explores different ideas and concepts in depth. " * 50,
    user: users.sample
  )
end

# Create 5 comments per post (2500 total)
puts "Creating 2500 comments (5 per post)..."
posts.each do |post|
  5.times do |i|
    Comment.create!(
      body: "Comment #{i + 1} on post #{post.id}",
      post: post,
      user: users.sample
    )
  end
end

puts "Done! Created #{User.count} users, #{Post.count} posts, #{Comment.count} comments."
