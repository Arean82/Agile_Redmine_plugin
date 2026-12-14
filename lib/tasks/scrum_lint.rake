# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

namespace :redmine do
  namespace :plugins do
    namespace :Agile_Redmine_plugin do
      desc 'Syntax-check Ruby and Rake files, compile ERB, and parse SVG, locale and API files'
      task :lint do
        plugin_root = File.expand_path('../..', __dir__)
        failures = []

        ruby_files = Dir[File.join(plugin_root, '**', '*.{rb,rake}')]
        ruby_files.each do |file|
          result = system('ruby', '-c', file, :out => File::NULL, :err => File::NULL)
          failures << "ruby: #{file}" unless result
        end

        erb_files = Dir[File.join(plugin_root, '**', '*.erb')]
        erb_files.each do |file|
          begin
            ERB.new(File.read(file)).src
          rescue StandardError => e
            failures << "erb: #{file} (#{e.class}: #{e.message})"
          end
        end

        # Structural check only: REXML is a bundled gem that Redmine's bundle does
        # not include, so requiring it aborts the task on a clean CI install.
        svg_files = Dir[File.join(plugin_root, 'assets', '**', '*.svg')]
        svg_files.each do |file|
          content = File.read(file).strip
          well_formed = (content.start_with?('<?xml') || content.start_with?('<svg')) &&
                        content.end_with?('</svg>') &&
                        content.include?('<svg')
          failures << "svg: #{file} (truncated or missing root element)" unless well_formed
        end

        locale_files = Dir[File.join(plugin_root, 'config', 'locales', '*.yml')]
        api_files = [File.join(plugin_root, 'openapi', 'scrum.yml')].select { |file| File.exist?(file) }
        (locale_files + api_files).each do |file|
          begin
            YAML.load_file(file)
          rescue StandardError => e
            failures << "yaml: #{file} (#{e.class}: #{e.message})"
          end
        end

        puts "Checked #{ruby_files.size} Ruby/Rake files, #{erb_files.size} ERB templates, #{svg_files.size} SVG assets, #{locale_files.size} locale files, #{api_files.size} API file(s)."
        if failures.empty?
          puts 'Lint clean.'
        else
          puts 'Lint failures:'
          failures.each { |failure| puts "  #{failure}" }
          abort 'Lint failed.'
        end
      end
    end
  end
end
