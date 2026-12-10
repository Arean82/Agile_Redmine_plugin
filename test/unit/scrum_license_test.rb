require File.expand_path('../../test_helper', __FILE__)

# Guards the licence contradiction: headers claimed CC BY-ND "no derivatives"
# while license.txt and the README badge claimed MIT.
class ScrumLicenseTest < ActiveSupport::TestCase

  PLUGIN_ROOT = File.expand_path('../../..', __FILE__)

  def test_license_file_is_mit
    text = File.read(File.join(PLUGIN_ROOT, 'license.txt'))
    assert text.start_with?('MIT License'), 'license.txt must be the MIT text'
    assert_includes text, 'Permission is hereby granted, free of charge'
  end

  def test_no_source_file_claims_no_derivatives
    offenders = Dir.glob(File.join(PLUGIN_ROOT, '{app,lib,config,db,assets}/**/*.{rb,erb,yml,js,css,rsb}')).select do |path|
      content = File.read(path, encoding: 'utf-8')
      content.include?('no derivatives') ||
        content.include?('NoDerivatives') ||
        content.include?('creativecommons.org/licenses/by-nd')
    end
    assert_equal [], offenders, 'These files still carry the CC BY-ND licence claim'
  end

  def test_every_ruby_and_locale_file_carries_the_mit_header
    files = Dir.glob(File.join(PLUGIN_ROOT, '{app,lib,config}/**/*.rb')) +
            Dir.glob(File.join(PLUGIN_ROOT, 'config/locales/*.yml')) +
            [File.join(PLUGIN_ROOT, 'init.rb')]
    missing = files.reject { |path| File.read(path, encoding: 'utf-8').include?('Licence: MIT') }
    assert_equal [], missing, 'These source files have no MIT header'
  end

end
