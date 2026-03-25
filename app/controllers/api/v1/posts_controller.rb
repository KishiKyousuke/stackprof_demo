class Api::V1::PostsController < ApplicationController
  def index
    posts = Post.all

    result = posts.map do |post|
      author = post.user
      keywords = extract_keywords(post.body)

      {
        id: post.id,
        title: post.title,
        slug: post.slug,
        keywords: keywords,
        author: author.name,
        comment_count: post.comments.count
      }
    end

    render json: result
  end

  private

  STOPWORDS = %w[
    the a an is are was were be been being have has had do does did will would
    could should may might must shall to of in on at for with by from this that
    these those it its we they them our their your its all any each few more
    most other some such than then there when where while who which how what
  ].freeze

  def extract_keywords(text)
    text.downcase
        .scan(/\b[a-z]{3,}\b/)
        .reject { |w| STOPWORDS.include?(w) }
        .tally
        .max_by(5) { |_, count| count }
        &.map(&:first) || []
  end
end
