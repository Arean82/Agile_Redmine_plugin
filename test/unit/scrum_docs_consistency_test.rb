# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The documents are part of the deliverable, so they are checked like code: each
# settings key exists in the docs, the manual's table of contents points at its
# own headings, every rake task is documented, and every label the settings page
# renders is translated in every locale file.
class ScrumDocsConsistencyTest < ActiveSupport::TestCase

  PLUGIN_ROOT = File.expand_path('../../..', __FILE__).freeze

  def read(name)
    File.read(File.join(PLUGIN_ROOT, name), encoding: 'utf-8')
  end

  def manual
    @manual ||= read('USER_MANUAL.md')
  end

  def readme
    @readme ||= read('README.md')
  end

  # Every symbol key declared inside the plugin's settings defaults block. The
  # block is brace-matched, because its first key sits on the same line as
  # `:default => {` and a line-based scan would silently skip it.
  def settings_keys
    init = read('init.rb')
    start = init.index(':default => {')
    assert_not_nil start, 'init.rb no longer declares the settings block'

    depth = 0
    finish = nil
    init[start..].each_char.with_index do |ch, offset|
      next unless depth.positive? || ch == '{'

      depth += 1 if ch == '{'
      depth -= 1 if ch == '}'
      if depth.zero?
        finish = start + offset
        break
      end
    end
    assert_not_nil finish, 'the settings block in init.rb is not closed'

    init[start..finish].scan(/:([a-z_0-9]+) =>/).flatten.uniq.reject { |key| key == 'default' }
  end

  # GitHub-style anchor: lower case, punctuation dropped, spaces to hyphens.
  def anchor_for(heading)
    heading.downcase.each_char.filter_map do |ch|
      if ch.between?('a', 'z') || ch.between?('0', '9')
        ch
      elsif ch == ' ' || ch == '-' || ch == '_'
        '-'
      end
    end.join.squeeze('-')
  end

  def test_every_settings_key_appears_in_the_documents
    documented = readme + manual
    missing = settings_keys.reject { |key| documented.include?(key) }

    assert_equal [], missing, 'These settings keys are in init.rb but not in README or USER_MANUAL'
  end

  def test_manual_table_of_contents_points_at_its_own_headings
    headings = manual.split("\n").select { |line| line.start_with?('## ') }
                     .map { |line| line.delete_prefix('## ').strip }
                     .reject { |heading| heading == 'Contents' }
    toc_lines = manual.split("\n").select { |line| line.include?('](') && line[0].between?('0', '9') }

    assert_equal headings.size, toc_lines.size, 'TOC entries and numbered sections disagree'

    headings.each_with_index do |heading, index|
      entry = toc_lines[index]
      assert_includes entry, '(#' + anchor_for(heading) + ')',
                      "TOC entry for section #{index + 1} does not point at its heading"
    end
  end

  def test_every_rake_task_is_documented_in_the_readme
    tasks = Dir.glob(File.join(PLUGIN_ROOT, 'lib', 'tasks', '*.rake')).flat_map do |path|
      content = File.read(path, encoding: 'utf-8')
      namespace = content.include?('namespace :demo') ? 'demo:' : ''
      content.scan(/^\s*task :([a-z_]+)/).flatten.map { |name| "#{namespace}#{name}" }
    end.uniq.sort

    missing = tasks.reject do |task|
      readme.include?("redmine:plugins:Agile_Redmine_plugin:#{task}")
    end

    assert_not_empty tasks
    assert_equal [], missing, 'These rake tasks are not documented in README'
  end

  # The README states counts that must match the tree; it said 60 test files while
  # the suite had 62, so the numbers are checked instead of trusted.
  def test_stability_row_matches_the_tree
    row = readme[/\| \*\*Stability\*\* \|(.*)\|/, 1]
    assert_not_nil row, 'README no longer has a Stability row'

    ruby_tests = Dir.glob(File.join(PLUGIN_ROOT, 'test', '**', '*_test.rb')).size
    js_tests = Dir.glob(File.join(PLUGIN_ROOT, 'test', 'javascript', '*.test.js')).size
    api = YAML.load_file(File.join(PLUGIN_ROOT, 'openapi', 'scrum.yml'))
    operations = api['paths'].values.sum { |path| path.keys.count { |verb| %w[get post put patch delete].include?(verb) } }

    locales = Dir.glob(File.join(PLUGIN_ROOT, 'config', 'locales', '*.yml')).size

    assert_includes row, "#{operations} documented API operations"
    assert_includes row, "#{ruby_tests} Ruby test files"
    assert_includes row, "#{js_tests} JavaScript test files"
    assert_includes row, "#{locales} locales"
  end

  # The README states how many jobs CI runs and how many test files each job picks
  # up. It said three jobs over 60 Ruby files and 6 JavaScript files long after the
  # tree held four jobs, 100 and 7, so the paragraph is checked against the tree and
  # the workflow instead of trusted.
  def test_readme_ci_paragraph_matches_the_workflow_and_the_tree
    paragraph = readme[/All four jobs run in CI.*?fails the build\./m] ||
                readme[/All \w+ jobs run in CI.*?fails the build\./m]
    assert_not_nil paragraph, 'README no longer describes the CI jobs'

    workflow = YAML.load_file(File.join(PLUGIN_ROOT, '.github', 'workflows', 'ci.yml'))
    jobs = workflow['jobs'].keys
    ruby_tests = Dir.glob(File.join(PLUGIN_ROOT, 'test', '**', '*_test.rb')).size
    js_tests = Dir.glob(File.join(PLUGIN_ROOT, 'test', 'javascript', '*.test.js')).size
    job_words = %w[zero one two three four five six seven eight nine ten]

    assert_includes paragraph, "All #{job_words.fetch(jobs.size, jobs.size)} jobs",
                    'README states a different number of CI jobs'
    assert_includes paragraph, "(#{ruby_tests} files)", 'README states a different Ruby test file count'
    assert_includes paragraph, "over the #{js_tests} files in", 'README states a different JavaScript test file count'
    assert_includes paragraph, 'sprint_deadlines', 'README does not describe the rake job'
  end

  # Asset tags build their URL from the plugin id, so a stale id silently 404s the
  # stylesheet or script instead of failing loudly.
  def test_asset_tags_use_the_registered_plugin_id
    registered = File.read(File.join(PLUGIN_ROOT, 'init.rb'), encoding: 'utf-8')
                     .scan(/Redmine::Plugin\.register :([A-Za-z_0-9]+)/).flatten.first
    assert_not_nil registered, 'init.rb no longer registers the plugin'

    offenders = Dir.glob(File.join(PLUGIN_ROOT, 'app', 'views', '**', '*.erb')).flat_map do |path|
      File.read(path, encoding: 'utf-8').scan(/:plugin => ['"]([A-Za-z_0-9]+)['"]/).flatten
          .reject { |id| id == registered }
          .map { |id| "#{path.sub(PLUGIN_ROOT + '/', '')} uses :plugin => #{id}" }
    end

    assert_equal [], offenders, 'Asset tags must use the registered plugin id'
  end

  # scrum.md is the narrative API guide; it documented 43 of 67 operations and had
  # two wrong verbs, so it is compared against the OpenAPI contract row by row.
  def api_key(method, path)
    normalised = path.sub('.json', '').gsub(/\{[a-z_0-9]+\}/, ':p').gsub(/:[a-z_0-9]+/, ':p')
    [method.upcase, normalised]
  end

  def test_api_guide_documents_every_operation
    api = YAML.load_file(File.join(PLUGIN_ROOT, 'openapi', 'scrum.yml'))
    verbs = %w[get post put patch delete]
    contract = api['paths'].flat_map do |path, operations|
      operations.keys.select { |verb| verbs.include?(verb) }.map { |verb| api_key(verb, path) }
    end

    guide = File.read(File.join(PLUGIN_ROOT, 'scrum.md'), encoding: 'utf-8')
    documented = guide.scan(/^\| `([A-Z]+)` \| `([^`]+)` \|/).map { |method, path| api_key(method, path) }

    assert_equal contract.sort, documented.sort,
                 'scrum.md must document exactly the operations in openapi/scrum.yml, with matching verbs'
  end

  # Help dialogs must not carry prose of their own: a hardcoded sentence cannot be
  # translated and forks the text away from config/locales.
  def test_help_partials_contain_no_hardcoded_prose
    offenders = Dir.glob(File.join(PLUGIN_ROOT, 'app', 'views', 'help', '**', '*.html.erb')).select do |path|
      text = File.read(path, encoding: 'utf-8')
      stripped = text.gsub(/<%.*?%>/m, '').gsub(/<[^>]+>/, '').gsub(/&[a-z]+;/, '')
      stripped.match?(/[A-Za-z\u00C0-\u00FF]{2,}/)
    end

    assert_equal [], offenders.map { |path| path.sub(PLUGIN_ROOT + '/', '') },
                 'These help partials still contain hardcoded text; move it to config/locales'
  end

  def test_settings_page_labels_are_translated_in_every_locale
    partial = read('app/views/settings/_scrum_settings.html.erb')
    keys = []
    partial.each_char.with_index do |_ch, index|
      next unless partial[index, 3] == 'l(:'

      rest = partial[(index + 3)..]
      key = rest.each_char.take_while { |ch| ch.between?('a', 'z') || ch.between?('0', '9') || ch == '_' }.join
      keys << key unless key.empty?
    end
    keys.uniq!

    core_locale = YAML.load_file(Rails.root.join('config', 'locales', 'en.yml'))
    core_keys = core_locale.values.first.keys

    Dir.glob(File.join(PLUGIN_ROOT, 'config', 'locales', '*.yml')).each do |path|
      locale = YAML.load_file(path).values.first
      missing = keys.reject { |key| locale.key?(key) || core_keys.include?(key) }
      assert_equal [], missing, "#{File.basename(path)} is missing labels used by the settings page"
    end
  end
end
