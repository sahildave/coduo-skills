export const SITE = "https://www.coduo.co"

export interface Feed {
  repository: string
  tagPrefix?: string
}

export const FEEDS: Record<string, Feed> = {
  calendar: { repository: "Coduo-Studio/menubar-calendar" },
  email: { repository: "Coduo-Studio/menubar-email" },
  todo: { repository: "Coduo-Studio/menubar-todo" },
  habit: { repository: "Coduo-Studio/menubar-habit" },
  foldir: { repository: "Coduo-Studio/folder-shelf" },
}
