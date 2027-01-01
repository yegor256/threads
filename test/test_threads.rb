# frozen_string_literal: true

# SPDX-FileCopyrightText: Copyright (c) 2018-2026 Yegor Bugayenko
# SPDX-License-Identifier: MIT

require 'concurrent'
require 'logger'
require 'minitest/autorun'
require 'stringio'
require_relative '../lib/threads'

# Threads test.
# Author:: Yegor Bugayenko (yegor256@gmail.com)
# Copyright:: Copyright (c) 2018-2026 Yegor Bugayenko

class ThreadsTest < Minitest::Test
  def test_multiple_threads
    done = Concurrent::AtomicFixnum.new
    Threads.new(10).assert do
      done.increment
    end
    assert_equal(10, done.value)
  end

  def test_multiple_threads_with_cap
    done = Concurrent::AtomicFixnum.new
    Threads.new(3).assert(20) do
      done.increment
    end
    assert_equal(20, done.value)
  end

  def test_slow_threads
    done = Concurrent::AtomicFixnum.new
    Threads.new(3).assert(20) do
      sleep(0.1)
      done.increment
    end
    assert_equal(20, done.value)
  end

  def test_multiple_threads_with_errors
    log = FakeLog.new
    assert_raises(StandardError) do
      Threads.new(3, log: log).assert(20) do
        this_code_is_broken
      end
    end
    assert_equal(3, log.logs.count)
  end

  def test_logs_exception_backtrace
    out = StringIO.new
    assert_raises(StandardError) do
      Threads.new(1, log: Logger.new(out)).assert do
        raise(RuntimeError, 'failed thread for testing')
      end
    end
    assert_match(/failed thread for testing.*test_threads\.rb:/m, out.string)
    refute_includes(out.string, '#<Backtrace:')
  end

  def test_prints_exception_backtrace
    out = StringIO.new
    assert_raises(StandardError) do
      Threads.new(1, log: out).assert do
        raise(RuntimeError, 'failed thread for testing')
      end
    end
    assert_includes(out.string, 'failed thread for testing')
    assert_includes(out.string, 'test_threads.rb:')
  end

  def test_initialize_with_invalid_shutdown_timeout
    assert_equal(
      "shutdown_timeout can't be negative or zero: 0",
      assert_raises(ArgumentError) do
        Threads.new(3, shutdown_timeout: 0)
      end.message
    )
  end

  def test_initialize_with_invalid_task_timeout
    assert_equal(
      "task_timeout can't be negative or zero: -5",
      assert_raises(ArgumentError) do
        Threads.new(3, task_timeout: -5)
      end.message
    )
  end

  def test_custom_timeout_parameters
    assert_equal(
      "Only 0 out of 1 threads completed within the task timeout of 1s",
      assert_raises(StandardError) do
        Threads.new(1, task_timeout: 1, shutdown_timeout: 1).assert do
          sleep(3)
        end
      end.message
    )
  end

  def test_custom_timeout_parameters_for_assert
    assert_equal(
      "Only 0 out of 1 threads completed within the task timeout of 1s",
      assert_raises(StandardError) do
        Threads.new(1).assert(shutdown_timeout: 1, task_timeout: 1) do
          sleep(3)
        end
      end.message
    )
  end

  def test_raises_when_task_timeout_expires
    # Regression for #217: assert must not return success when
    # the task deadline expires and the pool shutdown wait
    # outlives it.
    error = assert_raises(StandardError) do
      Threads.new(1, task_timeout: 0.01, shutdown_timeout: 0.5).assert do
        sleep(0.3)
      end
    end
    assert_match(/threads completed within the task timeout of 0.01s/, error.message)
  end

  class FakeLog
    attr_reader :logs

    def initialize
      @logs = []
    end

    def error(msg)
      @logs << msg
    end
  end
end
