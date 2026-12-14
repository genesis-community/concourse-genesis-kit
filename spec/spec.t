#!/usr/bin/env perl
use strict;
use warnings;
use FindBin;

# kit-validator's lib is either on PERL5LIB (kit-CI convention) or
# supplied via the KIT_VALIDATOR_LIB env var (local iteration).
BEGIN { require lib; lib->import($ENV{KIT_VALIDATOR_LIB}) if $ENV{KIT_VALIDATOR_LIB} }

use Genesis::Kit::Validator::Spec qw/kit_dir test_env/;
use Test::More;

kit_dir("$FindBin::Bin/..");

# --- small-footprint ---------------------------------------------------------
test_env(name => 'small-footprint-no-tls',           cloud_config => 'aws', cpi => 'aws');
# small-footprint-provided-cert: provided cert doesnt do anything
test_env(name => 'small-footprint-self-signed-cert', cloud_config => 'aws', cpi => 'aws');
test_env(name => 'small-footprint-prometheus',       cloud_config => 'aws', cpi => 'aws');

# --- ocfp --------------------------------------------------------------------
test_env(name => 'ocfp-prometheus',                  cloud_config => 'aws', cpi => 'aws');
# Concourse 8.3.1 and later refuse a vault URL without an http(s) scheme,
# so the check rejects one before the deploy starts.
test_env(
	name            => 'ocfp-vault-url-no-scheme',
	cloud_config    => 'aws',
	cpi             => 'aws',
	output_matchers => {
		genesis_check => qr/vault_url\s+must\s+be\s+an\s+http\(s\)\s+URL(?s:.*)Could not run 'check' hook successfully/,
	},
);

# --- full --------------------------------------------------------------------
test_env(name => 'full-no-tls',                      cloud_config => 'aws', cpi => 'aws');
# full-provided-cert: provided cert doesnt do anything
test_env(name => 'full-self-signed-cert',            cloud_config => 'aws', cpi => 'aws');
test_env(name => 'full-all-params',                  cloud_config => 'aws', cpi => 'aws');
test_env(name => 'full-github-teams',                cloud_config => 'aws', cpi => 'aws');

# --- workers -----------------------------------------------------------------
test_env(
	name         => 'workers-custom-exodus-mount',
	exodus       => 'workers-custom-exodus-mount',
	cloud_config => 'aws',
	cpi          => 'aws',
);

# --- resolute ----------------------------------------------------------------
test_env(name => 'resolute',                         cloud_config => 'aws', cpi => 'aws');
test_env(name => 'resolute-no-haproxy',              cloud_config => 'aws', cpi => 'aws');
test_env(name => 'resolute-small-footprint',         cloud_config => 'aws', cpi => 'aws');
test_env(name => 'resolute-mgmt',                    cloud_config => 'aws', cpi => 'aws');

# The two envs below are rejected by the blueprint at every step, so all
# three matchers are set; declaring genesis_check alone would stop the
# pipeline there and retire the manifest assertion.
test_env(
	name            => 'resolute-wrong-stemcell-os',
	cloud_config    => 'aws',
	cpi             => 'aws',
	output_matchers => {
		genesis_add_secrets => qr/stemcell os to/,
		genesis_check       => qr/stemcell os to/,
		genesis_manifest    => qr/stemcell os to/,
	},
);
test_env(
	name            => 'resolute-stemcell-without-feature',
	cloud_config    => 'aws',
	cpi             => 'aws',
	output_matchers => {
		genesis_add_secrets => qr/Enable the feature and remove that parameter/,
		genesis_check       => qr/Enable the feature and remove that parameter/,
		genesis_manifest    => qr/Enable the feature and remove that parameter/,
	},
);

# --- update order ------------------------------------------------------------
# The manifest sets `update.serial: false`, so BOSH updates consecutive
# non-serial instance groups in parallel. When web ran beside db, web
# started before db's post-start finished and its canary watch expired.
# Every golden that has both a web and a db instance group must list db
# first and give it `update.serial: true`, so BOSH finishes db before it
# starts web.
subtest 'db updates serially and ahead of web' => sub {
	my $checked = 0;
	for my $golden (sort glob("$FindBin::Bin/results/*.yml")) {
		open my $fh, '<', $golden or die "cannot read $golden: $!";
		my (@groups, $in_groups, $in_update);
		while (my $line = <$fh>) {
			chomp $line;
			if ($line =~ /^instance_groups:/) { $in_groups = 1; next }
			next unless $in_groups;
			last if $line =~ /^[^-\s]/;
			if ($line =~ /^- /) {
				push @groups, { name => '', serial => 0 };
				$in_update = 0;
			}
			if    ($line =~ /^(?:- |  )name: (\S+)\s*$/) { $groups[-1]{name} = $1 }
			elsif ($line =~ /^  update:/)                 { $in_update = 1 }
			elsif ($line =~ /^    serial: true\s*$/)      { $groups[-1]{serial} = 1 if $in_update }
			elsif ($line =~ /^  \S/)                      { $in_update = 0 }
		}
		close $fh;
		my %at = map { $groups[$_]{name} => $_ } 0 .. $#groups;
		next unless exists $at{web} && exists $at{db};
		$checked++;
		my $name = $golden =~ s{.*/}{}r;
		ok $at{db} < $at{web},        "$name lists db before web";
		ok $groups[$at{db}]{serial}, "$name gives db update.serial: true";
	}
	ok $checked >= 4, "found goldens with both web and db ($checked)";
};

done_testing;
