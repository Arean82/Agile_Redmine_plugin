# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

namespace :redmine do
  namespace :plugins do
    namespace :scrum do
      desc 'Syntax-check every Ruby file and compile every ERB template in the plugin'
      task :lint do
        plugin_root = File.expand_path('../..', __dir__)
        failures = []

        ruby_files = Dir[File.join(plugin_root, '**', '*.rb')]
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

        locale_files = Dir[File.join(plugin_root, 'config', 'locales', '*.yml')]
        locale_files.each do |file|
          begin
            YAML.load_file(file)
          rescue StandardError => e
            failures << "yaml: #{file} (#{e.class}: #{e.message})"
          end
        end

        puts "Checked #{ruby_files.size} Ruby files, #{erb_files.size} ERB templates, #{locale_files.size} locale files."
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
