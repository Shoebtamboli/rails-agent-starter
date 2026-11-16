# Where model-written code runs (see the Code execution section of the README). By default
# a sandbox reads system programs and libraries, writes only its own run folder, and has no network.
class ApplicationSandbox < MXC::Sandbox
  timeout 60
  # macOS can't cap memory. Cap processes with the container instead (docker run --pids-limit).
  limits(**{ cpu_time: 30, memory: (1.gigabyte unless RUBY_PLATFORM.include?("darwin")) }.compact)
  priority :low

  # Asked once per process. A host that can't start a sandbox (Linux without Bubblewrap,
  # a default Docker container) hides the Code button instead of failing at boot.
  def self.available?
    return @available if defined?(@available)

    availability = new.availability
    Rails.logger.warn("Code execution is off: #{availability.reason} #{availability.remediation}") unless availability.supported?
    @available = availability.supported?
  end
end
