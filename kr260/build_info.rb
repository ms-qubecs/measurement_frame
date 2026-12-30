# Build ID to identify the source of a bitstream. It is embedded in USERCODE (UserID) of the
# bitstream, and returned by the UDP command E10007.
#
# The upper 7 digits are the git commit, and the last digit is 0 if the files for the build are
# the same as the commit, or 1 if they have uncommitted changes. It is ffffffff if unknown.
module BuildInfo

  # files which affect the bitstream
  FILES = "sources ipcores scripts create_prj.rb create_prj_eval_latency.rb vivado_util.rb build_info.rb"

  UNKNOWN = "ffffffff"

  def self.build_id()
    commit = `git rev-parse HEAD 2>/dev/null`.strip
    return UNKNOWN unless $?.success? && commit =~ /\A[0-9a-f]{40}/
    changes = `git status --porcelain -- #{FILES} 2>/dev/null`
    return UNKNOWN unless $?.success?
    commit[0, 7] + (changes.empty? ? "0" : "1")
  end

  # generate a constraint file to set USERCODE of the bitstream
  def self.write_constraints(path, id)
    File.write(path, "set_property BITSTREAM.CONFIG.USERID 0x#{id.upcase} [current_design]\n")
  end

end
