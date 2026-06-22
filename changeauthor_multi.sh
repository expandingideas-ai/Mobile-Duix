#!/bin/bash

#
# Change the Git history of a repository
# Multi-author version: select multiple old identities and rewrite all of them
# to one new name/email in a single run.
#
# WARNING: Running this script rewrites Git history for all collaborators.
#

VERSION="v2.5.0-multi"

SHOW_HELP=0
SHOW_VERSION=0
REPOSITORY_VERIFIED=0
SHOULD_EXECUTE=0
REMOTE_REPOSITORY=
USER_OLD_EMAILS=()
USER_NEW_EMAIL=
USER_NEW_NAME=
USER_GIT_DIR=
USER_WORK_TREE=
UPDATE_REMOTE=
DEFAULT_REMOTE="origin"
USER_REMOTE=

COLOR_RED=$'\e[31m'
COLOR_CYAN=$'\e[36m'
COLOR_YELLOW=$'\e[93m'
COLOR_GREEN=$'\e[32m'
COLOR_RESET=$'\e[0m'

PARAMS=""

lowercase() {
  echo "$1" | awk '{print tolower($0)}'
}

trim() {
  echo "$1" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//'
}

add_old_emails_from_value() {
  local raw="$1"
  local item=""
  IFS=',' read -ra PARTS <<< "$raw"
  for item in "${PARTS[@]}"; do
    item="$(trim "$item")"
    if [ -n "$item" ]; then
      USER_OLD_EMAILS+=("$(lowercase "$item")")
    fi
  done
}

unique_old_emails() {
  local unique=()
  local email=""
  local exists=0
  for email in "${USER_OLD_EMAILS[@]}"; do
    exists=0
    for existing in "${unique[@]}"; do
      if [ "$existing" = "$email" ]; then
        exists=1
        break
      fi
    done
    if [ "$exists" = 0 ]; then
      unique+=("$email")
    fi
  done
  USER_OLD_EMAILS=("${unique[@]}")
}

while (("$#")); do
  case "$1" in
  -h | -\? | --help)
    SHOW_HELP=1
    ;;
  -v | -V | --version)
    SHOW_VERSION=1
    ;;
  -f | --force)
    REPOSITORY_VERIFIED=1
    SHOULD_EXECUTE=1
    ;;
  -o | --old-email | --old-emails)
    if [ "$2" ]; then
      add_old_emails_from_value "$2"
      shift
    else
      echo "${COLOR_RED}ERROR: Value for $1 is required."${COLOR_RESET} >&2
      exit 1
    fi
    ;;
  -o=*? | --old-email=*? | --old-emails=*?)
    add_old_emails_from_value "${1#*=}"
    ;;
  -e | --new-email)
    if [ "$2" ]; then
      USER_NEW_EMAIL="$2"
      shift
    else
      echo "${COLOR_RED}ERROR: Value for $1 is required."${COLOR_RESET} >&2
      exit 1
    fi
    ;;
  -e=*? | --new-email=*?)
    USER_NEW_EMAIL="${1#*=}"
    ;;
  -n | --new-name)
    if [ "$2" ]; then
      USER_NEW_NAME="$2"
      shift
    else
      echo "${COLOR_RED}ERROR: Value for $1 is required."${COLOR_RESET} >&2
      exit 1
    fi
    ;;
  -n=*? | --new-name=*?)
    USER_NEW_NAME="${1#*=}"
    ;;
  -r | --remote)
    if [ "$2" ]; then
      USER_REMOTE="$2"
      UPDATE_REMOTE=1
      shift
    else
      echo "${COLOR_RED}ERROR: Value for $1 is required."${COLOR_RESET} >&2
      exit 1
    fi
    ;;
  -r=*? | --remote=*?)
    USER_REMOTE="${1#*=}"
    UPDATE_REMOTE=1
    ;;
  -d | --git-dir)
    if [ "$2" ]; then
      USER_GIT_DIR="--git-dir=$2"
      shift
    else
      echo "${COLOR_RED}ERROR: Value for $1 is required."${COLOR_RESET} >&2
      exit 1
    fi
    ;;
  -d=*? | --git-dir=*?)
    USER_GIT_DIR="--git-dir=${1#*=}"
    ;;
  -w | --work-tree)
    if [ "$2" ]; then
      USER_WORK_TREE="--work-tree=$2"
      shift
    else
      echo "${COLOR_RED}ERROR: Value for $1 is required."${COLOR_RESET} >&2
      exit 1
    fi
    ;;
  -w=*? | --work-tree=*?)
    USER_WORK_TREE="--work-tree=${1#*=}"
    ;;
  -* | --*=)
    echo "${COLOR_RED}ERROR: Flag $1 is not a supported option."${COLOR_RESET} >&2
    exit 1
    ;;
  *)
    PARAMS="${PARAMS} $1"
    shift
    ;;
  esac
  shift
done

eval set -- "$PARAMS"
unique_old_emails

footerInfo() {
  echo ""
  echo "Based on change-git-author by Adam DeHaven"
  echo "Multi-author update added for selecting multiple old identities."
  echo ""
}

showVersion() {
  echo ""
  echo "${COLOR_YELLOW}changeauthor $VERSION${COLOR_RESET}"
  footerInfo
}

showHelp() {
  echo ""
  echo "Description:"
  echo "  Update Git commit author/committer history for one or more old email addresses."
  echo "  Multiple old emails are rewritten to one new name/email in a single run."
  echo ""
  echo "Usage:"
  echo "  ${COLOR_CYAN}./changeauthor_multi.sh${COLOR_RESET}"
  echo "  ${COLOR_CYAN}./changeauthor_multi.sh --old-emails old1@email.com,old2@email.com --new-email new@email.com --new-name \"New Name\"${COLOR_RESET}"
  echo ""
  echo "Options:"
  echo "  -o, --old-email, --old-emails   Old email(s) to replace. Use comma-separated values for multiple emails."
  echo "  -e, --new-email                 New/corrected email address."
  echo "  -n, --new-name                  New/corrected author name."
  echo "  -r, --remote                    Remote name to force-push after rewrite. Default: origin."
  echo "  -f, --force                     Non-interactive mode. Requires old email(s), new email, and new name."
  echo "  -d, --git-dir                   Path to .git directory. Use with --work-tree."
  echo "  -w, --work-tree                 Path to working tree."
  echo "  -v, --version                   Show version info."
  echo "  -h, --help                      Show help."
  echo ""
  echo "Interactive selection example:"
  echo "  Enter numbers like: ${COLOR_CYAN}1,3,5${COLOR_RESET}"
  echo ""
  echo "--------------------------------------------"
  footerInfo
}

if [ "$SHOW_HELP" == 1 ]; then
  showHelp
  exit
elif [ "$SHOW_VERSION" == 1 ]; then
  showVersion
  exit
fi

INSIDE_GIT_REPO="$(git ${USER_GIT_DIR} ${USER_WORK_TREE} rev-parse --is-inside-work-tree 2>/dev/null)"
if [ ! "$INSIDE_GIT_REPO" ]; then
  echo ""
  echo "${COLOR_RED}ERROR: This is not a git repository.${COLOR_RESET}"
  echo "${COLOR_YELLOW}Run this script inside a cloned Git repository.${COLOR_RESET}"
  exit 1
fi

# Interactive old-email selection.
if [ ${#USER_OLD_EMAILS[@]} -eq 0 ] && [ "$SHOULD_EXECUTE" == 0 ]; then
  echo ""
  echo "# ---------------------------------------- #"
  echo "# Change Multiple Authors for Git History  #"
  echo "# ---------------------------------------- #"
  echo ""
  echo "Commit Authors:"
  echo "--------------------------------------------"

  mapfile -t AUTHOR_LINES < <(git ${USER_GIT_DIR} ${USER_WORK_TREE} log --format='%an <%ae>%n%cn <%ce>' | sort -fu)

  if [ ${#AUTHOR_LINES[@]} -eq 0 ]; then
    echo "${COLOR_RED}ERROR: No commit authors found.${COLOR_RESET}"
    exit 1
  fi

  for i in "${!AUTHOR_LINES[@]}"; do
    printf "%s[%d] %s%s\n" "$COLOR_CYAN" "$((i + 1))" "${AUTHOR_LINES[$i]}" "$COLOR_RESET"
  done

  echo "--------------------------------------------"
  echo ""
  echo "Select every username/email you want to replace."
  echo "Example: ${COLOR_CYAN}1,3,5${COLOR_RESET}"
  echo ""
  read -p "Numbers to Replace: ${COLOR_CYAN}" SELECTED_NUMBERS
  echo "${COLOR_RESET}"

  IFS=',' read -ra SELECTED_PARTS <<< "$SELECTED_NUMBERS"
  for part in "${SELECTED_PARTS[@]}"; do
    part="$(trim "$part")"
    if ! [[ "$part" =~ ^[0-9]+$ ]]; then
      echo "${COLOR_RED}ERROR: Invalid selection '$part'. Use numbers separated by commas.${COLOR_RESET}"
      exit 1
    fi
    idx=$((part - 1))
    if [ "$idx" -lt 0 ] || [ "$idx" -ge "${#AUTHOR_LINES[@]}" ]; then
      echo "${COLOR_RED}ERROR: Selection '$part' is out of range.${COLOR_RESET}"
      exit 1
    fi
    email="$(echo "${AUTHOR_LINES[$idx]}" | sed -n 's/.*<\(.*\)>.*/\1/p')"
    USER_OLD_EMAILS+=("$(lowercase "$email")")
  done
  unique_old_emails
elif [ ${#USER_OLD_EMAILS[@]} -eq 0 ] && [ "$SHOULD_EXECUTE" == 1 ]; then
  echo "${COLOR_RED}ERROR: --old-emails is required when using --force.${COLOR_RESET}" >&2
  exit 1
fi

if [ ${#USER_OLD_EMAILS[@]} -eq 0 ]; then
  echo "${COLOR_RED}ERROR: At least one email to replace is required.${COLOR_RESET}" >&2
  exit 1
fi

# Check selected emails exist in author or committer history.
for old_email in "${USER_OLD_EMAILS[@]}"; do
  EXISTS="$(git ${USER_GIT_DIR} ${USER_WORK_TREE} log --format='%ae%n%ce' | awk '{print tolower($0)}' | grep -Fxi "$old_email")"
  if [ -z "$EXISTS" ]; then
    echo "${COLOR_YELLOW}The email '$old_email' does not exist in this repository history.${COLOR_RESET}"
    exit 1
  fi
done

if [ -z "$USER_NEW_EMAIL" ] && [ "$SHOULD_EXECUTE" == 0 ]; then
  echo ""
  echo "Enter the new/corrected email for the selected users."
  echo "----------------------------------------------------"
  read -p "New Email: ${COLOR_CYAN}" USER_NEW_EMAIL
  echo "${COLOR_RESET}"
elif [ -z "$USER_NEW_EMAIL" ] && [ "$SHOULD_EXECUTE" == 1 ]; then
  echo "${COLOR_RED}ERROR: --new-email is required.${COLOR_RESET}" >&2
  exit 1
fi

if [ -z "$USER_NEW_EMAIL" ]; then
  echo "${COLOR_RED}ERROR: New Email is required.${COLOR_RESET}" >&2
  exit 1
fi

if [ -z "$USER_NEW_NAME" ] && [ "$SHOULD_EXECUTE" == 0 ]; then
  echo ""
  echo "Enter the new/corrected name for the selected users."
  echo "---------------------------------------------------"
  read -p "New Name: ${COLOR_CYAN}" USER_NEW_NAME
  echo "${COLOR_RESET}"
elif [ -z "$USER_NEW_NAME" ] && [ "$SHOULD_EXECUTE" == 1 ]; then
  echo "${COLOR_RED}ERROR: --new-name is required.${COLOR_RESET}" >&2
  exit 1
fi

if [ -z "$USER_NEW_NAME" ]; then
  echo "${COLOR_RED}ERROR: New Name is required.${COLOR_RESET}" >&2
  exit 1
fi

ALL_REMOTE_REPOSITORIES=$(git ${USER_GIT_DIR} ${USER_WORK_TREE} remote 2>/dev/null)

if [ -z "$UPDATE_REMOTE" ] && [ -n "$ALL_REMOTE_REPOSITORIES" ] && [ "$SHOULD_EXECUTE" == 0 ]; then
  while true; do
    read -p "Would you like to update a remote repository? [y/n]: ${COLOR_CYAN}" UPDATE_REMOTE
    echo "${COLOR_RESET}"
    case $UPDATE_REMOTE in
    [Yy]*) UPDATE_REMOTE=1; break ;;
    [Nn]*) UPDATE_REMOTE=0; break ;;
    *) echo "${COLOR_YELLOW}You must enter 'y' or 'n'.${COLOR_RESET}" ;;
    esac
  done
elif [ "$SHOULD_EXECUTE" == 1 ] && [ -n "$ALL_REMOTE_REPOSITORIES" ]; then
  UPDATE_REMOTE=1
elif [ -z "$ALL_REMOTE_REPOSITORIES" ]; then
  UPDATE_REMOTE=0
fi

if [ "$UPDATE_REMOTE" == 1 ] && [ -z "$USER_REMOTE" ] && [ "$SHOULD_EXECUTE" == 0 ]; then
  echo ""
  echo "Existing Remote Repositories:"
  echo "--------------------------------------------"
  echo "${COLOR_CYAN}$(git ${USER_GIT_DIR} ${USER_WORK_TREE} remote show)${COLOR_RESET}"
  echo "--------------------------------------------"
  read -p "Remote Name [Press enter to use ${COLOR_YELLOW}${DEFAULT_REMOTE}${COLOR_RESET}]: ${COLOR_CYAN}" USER_REMOTE
  USER_REMOTE=${USER_REMOTE:-"$DEFAULT_REMOTE"}
  echo "${COLOR_RESET}"
elif [ "$UPDATE_REMOTE" == 1 ] && [ -z "$USER_REMOTE" ] && [ "$SHOULD_EXECUTE" == 1 ]; then
  USER_REMOTE="$DEFAULT_REMOTE"
  echo "${COLOR_YELLOW}--remote flag not present... proceeding with default remote '${USER_REMOTE}'.${COLOR_RESET}"
fi

if [ -z "$USER_REMOTE" ]; then
  USER_REMOTE="$DEFAULT_REMOTE"
fi

if [ "$UPDATE_REMOTE" == 1 ]; then
  USER_REMOTE_EXISTS="$(git ${USER_GIT_DIR} ${USER_WORK_TREE} remote show | grep -wxi "$USER_REMOTE")"
  REMOTE_REPOSITORY=$(git ${USER_GIT_DIR} ${USER_WORK_TREE} config --get remote.${USER_REMOTE}.url)

  if [ -z "$USER_REMOTE_EXISTS" ] || [ -z "$REMOTE_REPOSITORY" ]; then
    echo "${COLOR_YELLOW}The remote '${USER_REMOTE}' does not exist in this repository.${COLOR_RESET}"
    exit 1
  fi
fi

if [ "$UPDATE_REMOTE" == 1 ] && [ -n "$USER_REMOTE_EXISTS" ] && [ -n "$REMOTE_REPOSITORY" ] && [ "$REPOSITORY_VERIFIED" == 0 ]; then
  while true; do
    echo ""
    echo "Please verify that the remote repository shown below is correct:"
    echo "Remote URL: ${COLOR_YELLOW}${REMOTE_REPOSITORY}${COLOR_RESET}"
    echo "--------------------------------------------------------"
    read -p "${COLOR_RED}Is this the correct repository? [y/n]: ${COLOR_CYAN}" USER_CONFIRM
    echo "${COLOR_RESET}"
    case $USER_CONFIRM in
    [Yy]*) REPOSITORY_VERIFIED=1; break ;;
    [Nn]*) REPOSITORY_VERIFIED=0; break ;;
    *) echo "${COLOR_YELLOW}You must enter 'y' or 'n'.${COLOR_RESET}" ;;
    esac
  done
fi

if [ "$SHOULD_EXECUTE" == 0 ] && { [ "$REPOSITORY_VERIFIED" == 1 ] || [ "$UPDATE_REMOTE" == 0 ]; }; then
  while true; do
    echo ""
    echo "Are you sure you want to rewrite the entire history of this Git repository?"
    echo "-----------------------------------------------------------------------"
    echo "Old emails selected:"
    for old_email in "${USER_OLD_EMAILS[@]}"; do
      echo "  ${COLOR_CYAN}${old_email}${COLOR_RESET}"
    done
    echo ""
    echo "New email:  ${COLOR_CYAN}${USER_NEW_EMAIL}${COLOR_RESET}"
    echo "New name:   ${COLOR_CYAN}${USER_NEW_NAME}${COLOR_RESET}"
    if [ "$UPDATE_REMOTE" == 1 ] && [ -n "$USER_REMOTE" ] && [ -n "$REMOTE_REPOSITORY" ]; then
      echo "Remote:     ${COLOR_CYAN}${USER_REMOTE}${COLOR_RESET}"
      echo "Remote URL: ${COLOR_CYAN}${REMOTE_REPOSITORY}${COLOR_RESET}"
    fi
    echo ""
    echo "${COLOR_YELLOW}Note: Running this script rewrites history for all collaborators.${COLOR_RESET}"
    read -p "${COLOR_RED}Continue? [y/n]: ${COLOR_CYAN}" USER_CONFIRM
    echo "${COLOR_RESET}"
    case $USER_CONFIRM in
    [Yy]*) SHOULD_EXECUTE=1; break ;;
    [Nn]*) SHOULD_EXECUTE=0; break ;;
    *) echo "${COLOR_YELLOW}You must enter 'y' or 'n'.${COLOR_RESET}" ;;
    esac
  done
fi

echo ""

if [ "$SHOULD_EXECUTE" == 1 ]; then
  OLD_EMAILS_JOINED="$(IFS='|'; echo "${USER_OLD_EMAILS[*]}")"
  export OLD_EMAILS_JOINED USER_NEW_NAME USER_NEW_EMAIL

  git ${USER_GIT_DIR} ${USER_WORK_TREE} filter-branch -f --env-filter '
    lower_committer_email="$(echo "$GIT_COMMITTER_EMAIL" | awk "{print tolower(\$0)}")"
    lower_author_email="$(echo "$GIT_AUTHOR_EMAIL" | awk "{print tolower(\$0)}")"

    OLD_IFS="$IFS"
    IFS="|"
    for OLD_EMAIL in $OLD_EMAILS_JOINED; do
      if [ "$lower_committer_email" = "$OLD_EMAIL" ]; then
        export GIT_COMMITTER_NAME="$USER_NEW_NAME"
        export GIT_COMMITTER_EMAIL="$USER_NEW_EMAIL"
      fi
      if [ "$lower_author_email" = "$OLD_EMAIL" ]; then
        export GIT_AUTHOR_NAME="$USER_NEW_NAME"
        export GIT_AUTHOR_EMAIL="$USER_NEW_EMAIL"
      fi
    done
    IFS="$OLD_IFS"
  ' --tag-name-filter cat -- --branches --tags

  echo ""
  echo "${COLOR_GREEN}Successfully updated local commit author info.${COLOR_RESET}"

  if [ "$UPDATE_REMOTE" == 1 ] && [ -n "$REPOSITORY_VERIFIED" ]; then
    echo ""
    echo "Preparing to push to remote '${USER_REMOTE}'..."
    echo "${COLOR_YELLOW}You have 5 seconds to cancel (Ctrl + C)${COLOR_RESET}"
    sleep 5
    git ${USER_GIT_DIR} ${USER_WORK_TREE} push --force --tags "$USER_REMOTE" 'refs/heads/*'
    echo ""
    echo "${COLOR_GREEN}Successfully updated remote commit author info.${COLOR_RESET}"
  fi
else
  echo "${COLOR_YELLOW}Changes Cancelled.${COLOR_RESET}"
  echo "${COLOR_YELLOW}No changes were pushed to remote '${USER_REMOTE}'.${COLOR_RESET}"
fi

REPOSITORY_VERIFIED=0
SHOULD_EXECUTE=0
UPDATE_REMOTE=0
USER_GIT_DIR=
USER_WORK_TREE=
