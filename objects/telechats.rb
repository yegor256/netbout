# frozen_string_literal: true

# SPDX-FileCopyrightText: Copyright (c) 2009-2026 Yegor Bugayenko
# SPDX-License-Identifier: MIT

require_relative 'nb'

# Telechats.
# Author:: Yegor Bugayenko (yegor256@gmail.com)
# Copyright:: Copyright (c) 2009-2026 Yegor Bugayenko
# License:: MIT
class Nb::Telechats
  def initialize(pgsql)
    @pgsql = pgsql
  end

  def add(chat, human)
    @pgsql.exec('UPDATE human SET telechat = $1 WHERE identity = $2', [chat, human.identity])
  end

  def chat_of(human)
    rows = @pgsql.exec('SELECT telechat FROM human WHERE identity = $1', [human.identity])
    return nil if rows.empty? || rows[0]['telechat'].nil?
    rows[0]['telechat'].to_i
  end

  def identity_of(chat)
    rows = @pgsql.exec('SELECT identity FROM human WHERE telechat = $1', [chat])
    return nil if rows.empty?
    rows[0]['identity']
  end

  def exists?(chat)
    !@pgsql.exec('SELECT identity FROM human WHERE telechat = $1', [chat]).empty?
  end
end
