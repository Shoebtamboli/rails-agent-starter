class SkillsController < ApplicationController
  layout "settings"

  def index
    @skills = Skill.all
  end
end
