# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# The project's Definition of Done lines. Reading follows the project module;
# writing needs manage_dod_items.
class AgileDodItemsController < ApplicationController
  accept_api_auth :show, :update

  before_action :find_project_by_project_id
  before_action :authorize

  def show
    respond_to do |format|
      format.html { redirect_to :controller => 'projects', :action => 'settings', :tab => 'dod', :id => @project }
      format.api { render :json => items_json }
    end
  end

  def update
    labels = Array(params[:labels]).map { |value| value.to_s.strip }

    if labels.empty? && params[:labels].present?
      render :json => { :errors => ['no labels given'] }, :status => 422
      return
    end

    required, from_flags = required_labels(labels)

    AgileDodItem.transaction do
      keep = []
      labels.each_with_index do |label, index|
        next if label.empty?

        item = AgileDodItem.find_or_initialize_by(:project_id => @project.id, :label => label)
        item.position = index + 1
        item.required = from_flags ? required.include?(index) : (required.empty? || required.include?(label))
        item.save!
        keep << item.id
      end
      if keep.empty?
        AgileDodItem.where(:project_id => @project.id).destroy_all
      else
        AgileDodItem.where(:project_id => @project.id).where.not(:id => keep).destroy_all
      end
    end

    respond_to do |format|
      format.html do
        flash[:notice] = l(:notice_successful_update)
        redirect_to :controller => 'projects', :action => 'settings', :tab => 'dod', :id => @project
      end
      format.api { render :json => items_json }
    end
  end

  private

  # The settings form posts one flag per row, keyed by the row index, so a
  # checkbox that is left empty still occupies its row. The API instead sends
  # the labels that are required; both arrive here as one list of required rows.
  def required_labels(labels)
    flags = params[:required_flags]
    if flags.respond_to?(:each_pair)
      chosen = []
      flags.each_pair do |index, flag|
        position = index.to_i
        chosen << position if flag.to_s == '1' && !labels[position].to_s.empty?
      end
      return [chosen, true]
    end

    [Array(params[:required]).map { |value| value.to_s.strip }, false]
  end

  def items_json
    {
      :project_id => @project.id,
      :items => AgileDodItem.for_project(@project).map { |item|
        { :id => item.id, :label => item.label, :position => item.position, :required => item.required }
      }
    }
  end
end
