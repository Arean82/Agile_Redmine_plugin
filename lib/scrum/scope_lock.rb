# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # A locked sprint that has already started refuses scope changes from users
  # without manage_sprints. Spillover and the automatic close must still move
  # issues out, so they wrap their work in `unlocked`.
  module ScopeLock
    KEY = :scrum_scope_lock_unlocked

    def self.unlocked
      previous = Thread.current[KEY]
      Thread.current[KEY] = true
      yield
    ensure
      Thread.current[KEY] = previous
    end

    def self.unlocked?
      Thread.current[KEY] == true
    end
  end
end
