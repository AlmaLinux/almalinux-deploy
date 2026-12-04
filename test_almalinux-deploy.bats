#!/usr/bin/env bats
source almalinux-deploy.sh -t

setup() {
    if [[ ${BATS_TEST_DESCRIPTION} =~ 'get_os_release_var' ]] \
       || [[ ${BATS_TEST_DESCRIPTION} =~ 'get_os_version' ]]; then
        MOCKED_OS_RELEASE=$(mktemp -p ${BATS_TMPDIR} osrel_XXXX )
    fi
}

teardown() {
    if [[ ${BATS_TEST_NAME} =~ 'get_os_release_var' ]] \
       || [[ ${BATS_TEST_DESCRIPTION} =~ 'get_os_version' ]]; then
        rm -f ${MOCKED_OS_RELEASE}
    fi
}

@test 'get_system_arch returns x86_64 architecture' {
    function uname() { echo 'x86_64'; }
    export -f uname
    run get_system_arch
    [[ ${status} -eq 0 ]]
    [[ ${output} == 'x86_64' ]]
}

@test 'get_system_arch returns aarch64 architecture' {
    function uname() { echo 'aarch64'; }
    export -f uname
    run get_system_arch
    [[ ${status} -eq 0 ]]
    [[ ${output} == 'aarch64' ]]
}

@test 'get_system_arch returns ppc64le architecture' {
    function uname() { echo 'ppc64le'; }
    export -f uname
    run get_system_arch
    [[ ${status} -eq 0 ]]
    [[ ${output} == 'ppc64le' ]]
}

@test 'get_system_arch returns s390x architecture' {
    function uname() { echo 's390x'; }
    export -f uname
    run get_system_arch
    [[ ${status} -eq 0 ]]
    [[ ${output} == 's390x' ]]
}

@test 'assert_run_as_root passes for root' {
    function id() { echo 0; }
    export -f id
    run assert_run_as_root
    [[ ${status} -eq 0 ]]
}

@test 'assert_run_as_root fails for user' {
    function id() { echo 1000; }
    export -f id
    run assert_run_as_root
    [[ ${status} -ne 0 ]]
}

@test 'assert_secureboot_disabled fails on enabled Secure Boot' {
    function mokutil() {
        case "$1" in
            '--sb-state' ) echo 'SecureBoot enabled' ;;
        esac
    }
    export -f mokutil
    run assert_secureboot_disabled
    [[ ${status} -ne 0 ]]
}

@test 'assert_secureboot_disabled passes on disabled Secure Boot' {
    function mokutil() {
        case "$1" in
            '--sb-state' ) echo 'SecureBoot disabled' ;;
        esac
    }
    export -f mokutil
    run assert_secureboot_disabled
    [[ ${status} -eq 0 ]]
}

@test 'get_os_release_var extracts VERSION_ID' {
    echo 'VERSION_ID="8"' >> ${MOCKED_OS_RELEASE}
    export OS_RELEASE_PATH="${MOCKED_OS_RELEASE}"
    run get_os_release_var 'VERSION_ID'
    [[ ${status} -eq 0 ]]
    [[ ${output} -eq 8 ]]
}

@test 'get_os_release_var extracts ID' {
    echo 'ID="centos"' >> ${MOCKED_OS_RELEASE}
    export OS_RELEASE_PATH="${MOCKED_OS_RELEASE}"
    run get_os_release_var 'ID'
    [[ ${status} -eq 0 ]]
    [[ ${output} == 'centos' ]]
}

@test 'get_os_release_var fails on missing variable' {
    export OS_RELEASE_PATH="${MOCKED_OS_RELEASE}"
    run get_os_release_var 'VERSION_ID'
    [[ ${status} -ne 0 ]]
    [[ ${output} =~ 'Error' ]]
}

@test 'get_release_file_url returns default URL' {
    run get_release_file_url '8' 'x86_64'
    [[ ${status} -eq 0 ]]
    [[ ${output} == 'https://repo.almalinux.org/almalinux/almalinux-release-latest-8.x86_64.rpm' ]]
}

@test 'get_release_file_url returns ALMA_RELEASE_URL environment variable' {
    export ALMA_RELEASE_URL='https://example.com/almalinux-release-latest-8.aarch64.rpm'
    run get_release_file_url '8' 'aarch64'
    [[ ${status} -eq 0 ]]
    [[ ${output} == "${ALMA_RELEASE_URL}" ]]
}

@test 'assert_supported_system passes on CentOS-8 x86_64' {
    for os_version in 8 9; do
      run assert_supported_system 'centos' "${os_version}" 'x86_64'
      [[ ${status} -eq 0 ]]
    done
}

@test 'assert_supported_system fails on unsupported architectures' {
    for arch in 'i686' 'armv7l'; do
        run assert_supported_system 'centos' '8' "${arch}"
        [[ ${status} -ne 0 ]]
        [[ ${output} =~ 'ERROR' ]]
    done
}

@test 'assert_supported_system fails on non-EL8' {
    for os_version in 6 7; do
        run assert_supported_system 'centos' "${os_version}" 'x86_64'
        [[ ${status} -ne 0 ]]
        [[ ${output} =~ 'ERROR' ]]
    done
}

@test 'assert_supported_system fails on unsupported distributions' {
    for os_id in 'fedora'; do
        run assert_supported_system "${os_id}" '8' 'x86_64'
        [[ ${status} -ne 0 ]]
        [[ ${output} =~ 'ERROR' ]]
    done
}

@test 'get_os_version detects CentOS 8.2 Core' {
    echo 'CentOS Linux release 8.2.2004 (Core)' >> ${MOCKED_OS_RELEASE}
    export REDHAT_RELEASE_PATH="${MOCKED_OS_RELEASE}"
    run get_os_version 'centos'
    [[ ${status} -eq 0 ]]
    [[ ${output} == '8.2' ]]
}

@test 'get_os_version detects CentOS 8.3' {
    echo 'CentOS Linux release 8.3.2011' >> ${MOCKED_OS_RELEASE}
    export REDHAT_RELEASE_PATH="${MOCKED_OS_RELEASE}"
    run get_os_version 'centos'
    [[ ${status} -eq 0 ]]
    [[ ${output} == '8.3' ]]
}

@test 'get_os_version reads OS_RELEASE' {
    echo 'VERSION_ID="8"' >> ${MOCKED_OS_RELEASE}
    export OS_RELEASE_PATH="${MOCKED_OS_RELEASE}"
    run get_os_version 'weirdos'
    [[ ${status} -eq 0 ]]
    [[ ${output} == '8' ]]
}

# Mocks for assert_compatible_os_version: no stage markers, almalinux-release 8.10
#
# $1 - NAME from /etc/os-release (default: CentOS Linux).
mock_compatible_os_version() {
    MOCKED_OS_NAME="${1:-CentOS Linux}"
    function get_status_of_stage() { return 1; }
    function save_status_of_stage() { :; }
    function rpm() { echo '8.10'; }
    function get_os_release_var() { echo "${MOCKED_OS_NAME}"; }
    export MOCKED_OS_NAME
    export -f get_status_of_stage save_status_of_stage rpm get_os_release_var
}

@test 'assert_compatible_os_version fails on EL 8.3' {
    mock_compatible_os_version
    run assert_compatible_os_version '8.3' 'mock-release.rpm'
    [[ ${status} -eq 1 ]]
    [[ ${output} == *'at least 8.4'* ]]
}

@test 'assert_compatible_os_version passes on EL 8.4' {
    mock_compatible_os_version
    run assert_compatible_os_version '8.4' 'mock-release.rpm'
    [[ ${status} -eq 0 ]]
}

@test 'assert_compatible_os_version passes on EL 8.10' {
    mock_compatible_os_version
    run assert_compatible_os_version '8.10' 'mock-release.rpm'
    [[ ${status} -eq 0 ]]
}

@test 'assert_compatible_os_version passes on EL 9.0' {
    mock_compatible_os_version
    run assert_compatible_os_version '9.0' 'mock-release.rpm'
    [[ ${status} -eq 0 ]]
}

@test 'assert_compatible_os_version passes on EL 9.1' {
    mock_compatible_os_version
    run assert_compatible_os_version '9.1' 'mock-release.rpm'
    [[ ${status} -eq 0 ]]
}

@test 'assert_compatible_os_version passes on EL 10.0' {
    mock_compatible_os_version
    run assert_compatible_os_version '10.0' 'mock-release.rpm'
    [[ ${status} -eq 0 ]]
}

@test 'assert_compatible_os_version passes on CentOS Stream 8' {
    mock_compatible_os_version 'CentOS Stream'
    run assert_compatible_os_version '8' 'mock-release.rpm'
    [[ ${status} -eq 0 ]]
}

# $1 - output of "rpm -qpl" for the package
mock_package_readable() {
    MOCKED_RPM_QPL="${1}"
    function rpm() {
        case "${1}" in
            -qpl) echo "${MOCKED_RPM_QPL}" ;;
            -q) echo 'rpm-4.19.1.1-30.el10.x86_64' ;;
        esac
    }
    export MOCKED_RPM_QPL
    export -f rpm
}

@test 'assert_package_readable passes if rpm lists the package files' {
    mock_package_readable '/etc/almalinux-release'
    run assert_package_readable '/root/mock-release.rpm'
    [[ ${status} -eq 0 ]]
    [[ ${output} =~ 'Check rpm reads almalinux-release package'[[:space:]]+'OK' ]]
}

@test 'assert_package_readable fails if rpm finds no files in the package' {
    mock_package_readable '(contains no files)'
    run assert_package_readable '/root/mock-release.rpm'
    [[ ${status} -eq 1 ]]
    [[ ${output} =~ 'Check rpm reads almalinux-release package'[[:space:]]+'ERROR' ]]
    [[ ${output} =~ "rpm-4.19.1.1-30.el10.x86_64 can't read mock-release.rpm" ]]
    [[ ${output} =~ 'migration-guide.html#downgrading-the-rpm-package' ]]
}

@test 'assert_package_readable fails if rpm fails on the package' {
    function rpm() { return 1; }
    export -f rpm
    run assert_package_readable '/root/mock-release.rpm'
    [[ ${status} -eq 1 ]]
    [[ ${output} =~ 'Nothing was changed on the system' ]]
}

# $1 - installed original branding packages, separated with space
# $2 - AlmaLinux packages dnf fails to install, separated with space
mock_replace_brand_packages() {
    MOCKED_INSTALLED_PKGS="${1}"
    MOCKED_DNF_FAILED_PKGS="${2:-}"
    BRANDING_PENDING_FILE="$(mktemp -d -p "${BATS_TMPDIR}" brand_XXXX)/branding_pkgs_pending"
    # the stage markers must not touch the system if the tests are run as root
    function get_status_of_stage() { return 1; }
    function save_status_of_stage() { :; }
    function rpm() {
        if [[ "${1}" == '-q' ]]; then
            [[ " ${MOCKED_INSTALLED_PKGS} " == *" ${2} "* ]]
            return
        fi
        return 0
    }
    # dnf install -y <package>
    function dnf() {
        echo 'mocked dnf output'
        [[ " ${MOCKED_DNF_FAILED_PKGS} " != *" ${3} "* ]]
    }
    export MOCKED_INSTALLED_PKGS MOCKED_DNF_FAILED_PKGS BRANDING_PENDING_FILE
    export -f get_status_of_stage save_status_of_stage rpm dnf
}

@test 'replace_brand_packages installs AlmaLinux branding packages' {
    mock_replace_brand_packages 'rocky-logos'
    run replace_brand_packages
    rm -rf "${BRANDING_PENDING_FILE%/*}"
    [[ ${status} -eq 0 ]]
    [[ ${output} =~ 'Remove rocky-logos packages' ]]
    [[ ${output} =~ 'Install almalinux-logos package'[[:space:]]+'OK' ]]
}

@test 'replace_brand_packages fails if almalinux-logos is not installed' {
    mock_replace_brand_packages 'rocky-logos rocky-backgrounds' 'almalinux-logos'
    run replace_brand_packages
    local -r pending="$(cat "${BRANDING_PENDING_FILE}")"
    rm -rf "${BRANDING_PENDING_FILE%/*}"
    [[ ${status} -eq 1 ]]
    [[ ${output} =~ 'Install almalinux-logos package'[[:space:]]+'ERROR' ]]
    [[ ${output} =~ 'Install almalinux-backgrounds package'[[:space:]]+'OK' ]]
    # only the failed package is left for the next run
    [[ "${pending}" == 'almalinux-logos' ]]
}

@test 'replace_brand_packages goes on if an optional package is not installed' {
    mock_replace_brand_packages 'rocky-logos rocky-backgrounds' 'almalinux-backgrounds'
    run replace_brand_packages
    local pending_exists=0
    [[ -e "${BRANDING_PENDING_FILE}" ]] && pending_exists=1
    rm -rf "${BRANDING_PENDING_FILE%/*}"
    [[ ${status} -eq 0 ]]
    [[ ${output} =~ 'Install almalinux-logos package'[[:space:]]+'OK' ]]
    [[ ${output} =~ 'Install almalinux-backgrounds package'[[:space:]]+'ERROR' ]]
    [[ ${output} =~ 'goes on without almalinux-backgrounds' ]]
    [[ ${pending_exists} -eq 0 ]]
}

@test 'replace_brand_packages installs packages left by a failed run' {
    # the original packages are removed already
    mock_replace_brand_packages ''
    echo 'almalinux-logos' > "${BRANDING_PENDING_FILE}"
    run replace_brand_packages
    local pending_exists=0
    [[ -e "${BRANDING_PENDING_FILE}" ]] && pending_exists=1
    rm -rf "${BRANDING_PENDING_FILE%/*}"
    [[ ${status} -eq 0 ]]
    [[ ! ${output} =~ 'Remove' ]]
    [[ ${output} =~ 'Install almalinux-logos package'[[:space:]]+'OK' ]]
    [[ ${pending_exists} -eq 0 ]]
}

@test 'replace_brand_packages does not duplicate packages of a failed run' {
    # the previous run has failed before the original package was removed
    mock_replace_brand_packages 'rocky-logos'
    echo 'almalinux-logos' > "${BRANDING_PENDING_FILE}"
    run replace_brand_packages
    rm -rf "${BRANDING_PENDING_FILE%/*}"
    [[ ${status} -eq 0 ]]
    [[ $(grep -c 'Install almalinux-logos package' <<< "${output}") -eq 1 ]]
}

@test 'local repository option accepts -l=URL' {
    run bash almalinux-deploy.sh -l=http://mirror.example.com/almalinux/ -v
    [[ ${status} -eq 0 ]]
    [[ ${output} == "${VERSION}" ]]
}

@test 'local repository option accepts -l URL' {
    run bash almalinux-deploy.sh -l http://mirror.example.com/almalinux/ -v
    [[ ${status} -eq 0 ]]
    [[ ${output} == "${VERSION}" ]]
}

@test 'local repository option accepts --local-repo URL' {
    run bash almalinux-deploy.sh --local-repo /mnt/almalinux -v
    [[ ${status} -eq 0 ]]
    [[ ${output} == "${VERSION}" ]]
}

@test 'local repository option fails without URL' {
    run bash almalinux-deploy.sh -l
    [[ ${status} -eq 2 ]]
    [[ ${output} =~ 'requires URL/path' ]]
    run bash almalinux-deploy.sh --local-repo --full
    [[ ${status} -eq 2 ]]
    run bash almalinux-deploy.sh -l=
    [[ ${status} -eq 2 ]]
    # nothing is left after the trailing slash is removed
    run bash almalinux-deploy.sh -l=/ -v
    [[ ${status} -eq 2 ]]
    run bash almalinux-deploy.sh -l / -v
    [[ ${status} -eq 2 ]]
}

@test 'exclude option accepts -e=LIST, -e LIST and --exclude LIST' {
    run bash almalinux-deploy.sh -e=kernel*,foo -v
    [[ ${status} -eq 0 ]]
    [[ ${output} == "${VERSION}" ]]
    run bash almalinux-deploy.sh -e 'kernel*,foo' -v
    [[ ${status} -eq 0 ]]
    [[ ${output} == "${VERSION}" ]]
    run bash almalinux-deploy.sh --exclude 'kernel*,foo' -v
    [[ ${status} -eq 0 ]]
    [[ ${output} == "${VERSION}" ]]
}

@test 'exclude option fails without a list of packages' {
    run bash almalinux-deploy.sh -e
    [[ ${status} -eq 2 ]]
    [[ ${output} =~ 'requires a list of packages' ]]
    run bash almalinux-deploy.sh --exclude -v
    [[ ${status} -eq 2 ]]
}
