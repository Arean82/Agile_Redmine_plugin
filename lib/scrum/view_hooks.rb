# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

module Scrum
  class ViewHooks < Redmine::Hook::ViewListener

    render_on(:view_issues_bulk_edit_details_bottom, :partial => 'scrum_hooks/issues/bulk_edit')
    render_on(:view_issues_context_menu_start,       :partial => 'scrum_hooks/context_menus/issues')
    render_on(:view_issues_form_details_bottom,      :partial => 'scrum_hooks/issues/form')
    render_on(:view_issues_show_details_bottom,      :partial => 'scrum_hooks/issues/show')
    render_on(:view_layouts_base_html_head,          :partial => 'scrum_hooks/head')
    render_on(:view_layouts_base_sidebar,            :partial => 'scrum_hooks/scrum_tips')
    render_on(:view_projects_show_sidebar_bottom,    :partial => 'scrum_hooks/projects/show_sidebar')

  end
end
