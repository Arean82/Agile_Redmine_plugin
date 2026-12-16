# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The User Manual button on the Agile (global) settings tab opens the plugin's
# USER_MANUAL.md rendered by Redmine, so the manual shown in the popup is the
# same file shipped with the plugin and cannot drift from it.
class AgileManualTest < Redmine::ControllerTest
  tests AgileManualController

  fixtures :users

  def test_requires_login
    get :show
    assert_response :redirect
    assert_match %r{/login}, @response.location
  end

  def test_renders_the_user_manual_file
    @request.session[:user_id] = 1
    get :show
    assert_response :success
    assert_select '#agile-user-manual h1', :text => /Agile Redmine plugin/
    assert_select '#agile-user-manual h2', :minimum => 5
  end

  # The manual ships its own Contents list. Redmine's CommonMark formatter draws
  # headings without ids, so without the ids added in Scrum::UserManual every one
  # of those links jumps nowhere.
  def test_every_contents_link_points_at_a_heading
    @request.session[:user_id] = 1
    get :show
    page = Nokogiri::HTML(response.body)
    anchors = page.css('#agile-user-manual a[href^="#"]').map { |link| link['href'][1..] }.uniq
    ids = page.css('#agile-user-manual [id]').map { |node| node['id'] }

    assert_not_empty anchors, 'the manual has no anchor links'
    assert_equal [], anchors - ids, 'Contents links with no heading to jump to'
  end

  def test_no_link_points_at_a_file_the_browser_cannot_open
    @request.session[:user_id] = 1
    get :show
    page = Nokogiri::HTML(response.body)
    relative = page.css('#agile-user-manual a').map { |link| link['href'].to_s }.
      select { |href| !href.start_with?('#') && href.include?('.md') }

    assert_equal [], relative, 'a link to a markdown file is a 404 inside Redmine'
  end
end
