# frozen_string_literal: true

require "optparse"
require "fileutils"

module Commands
  def self.run(argv = ARGV)
    options = {}
    optparse = OptionParser.new do |opts|
      opts.banner = <<~BANNER

        Hanami 2.x / 3.x authorization policy generator

          Usage:
            rokku -p tasks -a myapp          # Main app: app/policies/tasks_policy.rb   (Myapp::Policies::TasksPolicy)
            rokku -p tasks -s admin          # Slice: slices/admin/policies/tasks_policy.rb (Admin::Policies::TasksPolicy)
          Flags:
      BANNER

      opts.on("-p", "--policy POLICY", "Specify a policy name (e.g., tasks, users, posts) - REQUIRED.") do |policy|
        options[:policy] = policy
      end

      opts.on("-a", "--app APP", "Specify the main app name (e.g., myapp, mytasks) - used for main app policies.") do |app|
        options[:app] = app
      end

      opts.on("-s", "--slice SLICE", "Specify a slice name (e.g., admin, api) - used for slice policies.") do |slice|
        options[:slice] = slice
      end

      opts.on("-h", "--help", "Display help.") do
        puts opts
        exit
      end
    end

    begin
      optparse.parse!(argv)
    rescue OptionParser::InvalidOption, OptionParser::MissingArgument => e
      abort_with(optparse: optparse, message: e.message)
    end

    abort_with(optparse: optparse, message: "No options provided.") if options.empty?
    abort_with(optparse: optparse, message: "Policy name is required (-p or --policy).") unless options[:policy]
    if options[:app] && options[:slice]
      abort_with(optparse: optparse, message: "Cannot specify both --app and --slice.\nUse --app for main app policies, --slice for slice policies.")
    end
    unless options[:app] || options[:slice]
      abort_with(optparse: optparse, message: "Must specify either --app or --slice.\nUse --app for main app policies, --slice for slice policies.")
    end

    puts "Generating policy: #{options.inspect}"
    generate_policy(options[:policy], app_name: options[:app], slice_name: options[:slice])
  end

  def self.abort_with(optparse:, message:)
    puts "Error: #{message}"
    puts optparse
    exit 1
  end

  def self.camelize(name)
    name.split("_").map { |part| part.downcase.capitalize }.join
  end

  # Writes the policy file for the main app or a slice.
  def self.generate_policy(policy_name, app_name: nil, slice_name: nil)
    if slice_name
      namespace = camelize(slice_name)
      policies_dir = "slices/#{slice_name.downcase}/policies"
    elsif app_name
      namespace = camelize(app_name)
      policies_dir = "app/policies"
    else
      raise ArgumentError, "Please specify either app_name or slice_name."
    end

    policy_class_name = "#{camelize(policy_name)}Policy"

    # YOUR TURN (fixes 2 and 4) — step 6 of 6. Test: test/rokku/generator_test.rb
    #
    # This is still the Rokku 2 template. Change it so that:
    #   - fix 4: the class sits inside "module Policies", nested in the
    #     namespace module, because Hanami's autoloader (Zeitwerk) expects
    #     <Namespace>::Policies::<Name>Policy for app/policies/*.rb.
    #   - fix 2: every role list starts as an empty array instead of a
    #     commented-out line, so an untouched policy denies everyone.
    #   - the policy wraps the roles it receives with Array(roles).
    # Also fix the "Namespace:" line printed after generation (further down).
    #
    # Direction: edit the heredoc text only; the tests read the generated file
    # and also load it to check that it denies by default.
    policy_content = <<~RUBY
      # frozen_string_literal: true

      module #{namespace}
        class #{policy_class_name}
          def initialize(roles)
            @user_roles = roles
            # Uncomment the required roles and add the
            # appropriate user role to the @authorized_roles* array.
            # @authorized_roles_for_new = []
            # @authorized_roles_for_create = []
            # @authorized_roles_for_show = []
            # @authorized_roles_for_index = []
            # @authorized_roles_for_edit = []
            # @authorized_roles_for_update = []
            # @authorized_roles_for_destroy = []
          end

          def new?
            (@authorized_roles_for_new & @user_roles).any?
          end

          def create?
            (@authorized_roles_for_create & @user_roles).any?
          end

          def show?
            (@authorized_roles_for_show & @user_roles).any?
          end

          def index?
            (@authorized_roles_for_index & @user_roles).any?
          end

          def edit?
            (@authorized_roles_for_edit & @user_roles).any?
          end

          def update?
            (@authorized_roles_for_update & @user_roles).any?
          end

          def destroy?
            (@authorized_roles_for_destroy & @user_roles).any?
          end
        end
      end
    RUBY

    FileUtils.mkdir_p(policies_dir)
    policy_file = "#{policies_dir}/#{policy_name.downcase}_policy.rb"

    if File.exist?(policy_file)
      puts "Policy already exists: #{policy_file}."
      puts "Skipping generation."
    else
      File.write(policy_file, policy_content)
      puts "✓ Generated policy: #{policy_file}."
      puts "  Namespace: #{namespace}::#{policy_class_name}."
    end
    policy_file
  end
end
