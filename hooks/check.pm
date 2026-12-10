package Genesis::Hook::Check::Concourse v6.0.0;

use v5.20;
use warnings; # Genesis supports min perl v5.20.

# Only needed for development
BEGIN {push @INC, $ENV{GENESIS_LIB} ? $ENV{GENESIS_LIB} : $ENV{HOME}.'/.genesis/lib'}

# Parent class inheritance
use parent qw(Genesis::Hook::Check);

# Import required functions
use Genesis;

sub init {
  my ($class, %ops) = @_;
  my $obj = $class->SUPER::init(%ops);
  $obj->{ok} = 1; # Start assuming all checks will pass
  $obj->check_minimum_genesis_version('3.1.0-rc.20');
  return $obj;
}

sub perform {
  my ($self) = @_;

  # Skip cloud config checking as it's now handled separately

  # Check kit feature compatibility
  if ($self->want_feature('ocfp') && $self->want_feature('workers')) {
    $self->env->notify(
      error => "The 'ocfp' and 'workers' features cannot be used together: [#R{FAILED}]"
    );
    $self->{ok} = 0;
  }

  # Check mutual exclusivity of authentication methods
  my $auth_count = 0;
  for my $auth_feature (qw/github-oauth github-enterprise-oauth cf-oauth okta/) {
    $auth_count++ if $self->want_feature($auth_feature);
  }

  if ($auth_count > 1) {
    $self->env->notify(
      error => "Only one authentication method can be specified: [#R{FAILED}]"
    );
    $self->{ok} = 0;
  }

  # Check vault configuration
  if ($self->want_feature('vault-approle') && !$self->want_feature('vault')) {
    $self->env->notify(
      error => "The 'vault-approle' feature requires the 'vault' feature: [#R{FAILED}]"
    );
    $self->{ok} = 0;
  }

  # Concourse 8.3.1 and later refuse to start a web node whose vault URL
  # has no http(s) scheme.  When params.vault_url is unset, the ocfp
  # overlay falls back to $GENESIS_TARGET_VAULT, which is the vault's name
  # rather than its URL when the deployment repo refers to its vault by
  # name.  A spruce operator can't be resolved here, so it is left alone.
  if ($self->want_feature('ocfp')) {
    my $vault_url = $self->env->lookup('params.vault_url');
    my $source    = 'params.vault_url';
    unless (defined($vault_url)) {
      $vault_url = eval { $self->env->vault->ref } // '';
      $source    = 'the target vault reference';
    }
    if ($vault_url !~ /^\(\(/ && $vault_url !~ m{^https?://\S+$}) {
      $self->env->notify(
        error => "vault_url must be an http(s) URL, but $source is '$vault_url'. ".
                 "Set params.vault_url to the URL of the vault that holds the ".
                 "concourse approle credentials: [#R{FAILED}]"
      );
      $self->{ok} = 0;
    }
  }

  # Return the final result
  if ($self->{ok}) {
    $self->env->notify(success => "environment files [#G{OK}]");
  } else {
    $self->env->notify(error => "environment files [#R{FAILED}]");
  }

  return $self->done($self->{ok});
}

1;
# vim: set ts=2 sw=2 sts=2 noet fdm=marker foldlevel=1:
