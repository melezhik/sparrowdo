use v6;

unit module Sparrowdo::Utils;

use Sparrowdo::Bootstrap;

sub rakudo-linux-version () is export {
  'rakudo-moar-2026.07-01-linux-x86_64-gcc'
}

sub rakudo-linux-install-prefix () is export {
  '/opt/sparrowdo/rakudo'
}

sub generate-sparrowdo-harness (%args) is export {

  my $prefix = %args<prefix> || "default";

  say "[utils] generate-sparrowdo-harness" if %args<verbose>;
  say "[utils] clean up .sparrowdo directory" if %args<verbose>;

  if %args<verbose> {
    shell "if test -d .sparrowdo; then rm -rfv .sparrowdo; else echo '.sparrowdo dir does not exist'; fi";
  } else {
    shell "if test -d .sparrowdo; then rm -rf .sparrowdo; else : ; fi";
  }

  say "[utils] create .sparrowdo directory" if %args<verbose>;

  mkdir ".sparrowdo";

  if "{%args<sparrowfile>}".IO ~~ :f {

    say "copy {%args<sparrowfile>} to .sparrowdo/sparrowfile" if %args<verbose>;

    copy(%args<sparrowfile>, ".sparrowdo/sparrowfile");
  }

  say "[utils] generate bootstrap script: .sparrowdo/bootstrap.sh" if %args<verbose>;

  my $fh = open ".sparrowdo/bootstrap.sh", :w;
  $fh.say(bootstrap-script());
  $fh.close;

  say "[utils] generate sparrowrun.sh script: .sparrowdo/sparrowrun.sh" if %args<verbose>;

  $fh = open ".sparrowdo/sparrowrun.sh", :w;

  $fh.say("set -e");

  $fh.say("# deployment type: {%args<type>}");

  $fh.say("# activate sparrowdo shipped rakudo");

  $fh.say("eval \$({rakudo-linux-install-prefix()}/{rakudo-linux-version()}/scripts/set-env.sh --quiet 2>/dev/null)");

  $fh.say("# add binaries installed by rakupp");

  $fh.say("export PATH=/opt/rakupp/bin:\$PATH");

  $fh.say("# add binaries installed via zef install --to=home");
  
  $fh.say("export PATH=~/.raku/bin/:\$PATH");

  $fh.say("# if rakupp is installed, install Sparrow6 during deployment");

  $fh.say("if rakupp --info 1>/dev/null 2>\&1; then start=\$SECONDS; rakupp install --no-test --quiet Sparrow6; echo \"rakupp: Sparrow6 installed in: \$((SECONDS - start)) seconds\"; fi");
  $fh.say("if rakupp --info 1>/dev/null 2>\&1; then start=\$SECONDS; rakupp install --no-test --quiet Sparky-Job-Api; echo \"rakupp: Sparky-Job-Api installed in: \$((SECONDS - start)) seconds\"; fi");

  if %args<type> eq 'docker' {

    $fh.say("cd /var/.sparrowdo/env/$prefix/.sparrowdo");

  } elsif %args<localhost> {

    $fh.say("cd .sparrowdo/");

  } else {

    $fh.say("cd .sparrowdo/env/$prefix/.sparrowdo");

  }

  $fh.say("export SP6_CONFIG={%args<config>}") if %args<config> and %args<config>.IO ~~ :e ; 

  if %args<sync> {
    $fh.say("export SP6_REPO=file://\$PWD/{%args<sync>.IO.basename}")
  } else {
    $fh.say("export SP6_REPO={%args<repo>}") if %args<repo>;
  }

  $fh.say("export SP6_PREFIX=.sparrowdo/$prefix");
  $fh.say("export SP6_DEBUG=1") if %args<debug>;
  $fh.say("export SP6_CARTON_OFF={%*ENV<SP6_CARTON_OFF>}") if %*ENV<SP6_CARTON_OFF>;
  $fh.say("export SP6_TAGS='{%args<tags>}'") if %args<tags>;
  $fh.say("export SP6_FORMAT_COLOR=1") if %args<color>;

  if %args<secretsfile> {
    my $localsecretfile = %args<secretsfile>.IO.basename;
    $fh.say("if test -f ../{$localsecretfile}; then mv ../{$localsecretfile} secret.env || :; fi; rm -rf ../{$localsecretfile}");
  }
  if %args<sudo> && %args<type> eq 'default' {
    #$fh.say("# case1");
    if $%args<index-update> {
      $fh.say("sudo env PATH=\$PATH SP6_FORMAT_COLOR=\$SP6_FORMAT_COLOR SP6_PREFIX=\$SP6_PREFIX SP6_DEBUG=\$SP6_DEBUG SP6_REPO=\$SP6_REPO SP6_TAGS=\$SP6_TAGS raku -MSparrow6::Task::Repository -e Sparrow6::Task::Repository::Api.new.index-update;");
    }
    $fh.say("sudo env PATH=\$PATH SP6_FORMAT_COLOR=\$SP6_FORMAT_COLOR  SP6_CONFIG=\$SP6_CONFIG SP6_CARTON_OFF=\$SP6_CARTON_OFF SP6_PREFIX=\$SP6_PREFIX SP6_DEBUG=\$SP6_DEBUG SP6_REPO=\$SP6_REPO SP6_TAGS=\$SP6_TAGS bash -c 'if test -f secret.env; then source secret.env || :; fi; rm -rf secret.env; test -f vars.env && source vars.env; raku -MSparrow6::DSL sparrowfile'");
  } else {
    $fh.say("if test -f secret.env; then source secret.env || :; fi; rm -rf secret.env");
    if $%args<index-update> {
      $fh.say("raku -MSparrow6::Task::Repository -e Sparrow6::Task::Repository::Api.new.index-update");
    }
    $fh.say("test -f vars.env && source vars.env");
    $fh.say("raku -MSparrow6::DSL sparrowfile");
  }

  $fh.close;

  if %args<verbose> {
    say ".sparrowdo/sparrowrun.sh content";
    say slurp(".sparrowdo/sparrowrun.sh");
  }

  prepare-sparrowdo-files %( verbose => %args<verbose>, host => %args<host> || "" );

}

sub prepare-sparrowdo-files (%args?)  is export {

  say "[utils] prepare sparrowdo files" if %args<verbose>;
  say "[utils] cwd: {$*CWD}" if %args<verbose>;

  shell "touch .sparrowdo/sparrowdo.dummy";

  my @files;

  push @files, "config.raku" if "config.raku".IO ~~ :f;
  push @files, "templates" if "templates".IO ~~ :d;
  push @files, "tasks" if "tasks".IO ~~ :d;
  push @files, "files" if "files".IO ~~ :d;
  push @files, "conf" if "conf".IO ~~ :d;
  push @files, "data" if "data".IO ~~ :d;

  my $env-files-source-dir = "vars/";
  
  if %*ENV<SPARROWDO_ENV_FILE>:exists && %*ENV<SPARROWDO_ENV_FILE>.IO ~~ :d {
    say "[utils] SPARROWDO_ENV_FILE is set, copy env-files from {%*ENV<SPARROWDO_ENV_FILE>}" if %args<verbose>;
    $env-files-source-dir = %*ENV<SPARROWDO_ENV_FILE>;
  } 
  
  my $env-files-source = ( 
    %args<host>:exists && "{$env-files-source-dir}/vars.host-{%args<host>}.env".IO ~~ :f
  ) ?? "vars.host-{%args<host>}.env" !! "vars.env";

  
  if "{$env-files-source-dir}/{$env-files-source}".IO ~~ :f {
    say "[utils] copy {$env-files-source-dir}/{$env-files-source} to .sparrowdo/vars.env" if %args<verbose>;
    copy "{$env-files-source-dir}/{$env-files-source}", ".sparrowdo/vars.env";
  }

  if @files.elems > 0 {

    say "copy additional sparrowdo files: {@files.raku}" if %args<verbose>;

    if %args<verbose> {
      run "pwd";
      run "ls", "-l";
    }

    for @files -> $i {
      if %args<verbose> {
        say "cp -r $i .sparrowdo/$i ...";
      }
      run "cp", "-r", $i, ".sparrowdo/$i";
    }

  }

}

