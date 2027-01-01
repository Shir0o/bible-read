import { Reader, setDocument, timestamp } from './firebase';

export const SAMPLE = {
  planTitle: 'Sample plan',
  groupName: 'Sample group',
  memberName: 'Sam Sample',
  todayReading: 'Genesis 1',
};

export function dateKey(date = new Date()): string {
  const y = date.getFullYear();
  const m = String(date.getMonth() + 1).padStart(2, '0');
  const d = String(date.getDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

function addDays(date: Date, days: number): Date {
  return new Date(date.getFullYear(), date.getMonth(), date.getDate() + days);
}

function utcMidnight(date: Date): Date {
  return new Date(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()));
}

/** Marks today's habit so the check-in does not open over the seeded tabs. */
export async function seedShownUpToday(reader: Reader): Promise<void> {
  await setDocument(`users/${reader.uid}`, {
    name: reader.name,
    displayName: reader.name,
  });
  await setDocument(`users/${reader.uid}/reading/${dateKey()}`, { read: true });
}

/** A reader with a personal Plan and a Group, as Today, Circle and Path show. */
export async function seedReaderWithPlanAndGroup(
  reader: Reader,
): Promise<void> {
  const today = new Date();
  const planId = `sample-plan-${reader.uid}`;
  const groupId = `sample-group-${reader.uid}`;
  const samUid = `sam-${reader.uid}`;

  await seedShownUpToday(reader);

  const schedule = Array.from({ length: 7 }, (_, i) => ({
    day: i + 1,
    readings: [`Genesis ${i + 1}`],
  }));
  await setDocument(`custom_plans/${planId}`, {
    userId: reader.uid,
    title: SAMPLE.planTitle,
    description: 'A gentle sample plan for the website check',
    durationDays: 7,
    tags: ['Sample'],
    schedule,
    createdAt: timestamp(today),
  });
  await setDocument(`users/${reader.uid}/plan_progress/${planId}`, {
    planId,
    userId: reader.uid,
    startDate: timestamp(today),
    completedDays: [],
    isArchived: false,
  });

  await setDocument(`groups/${groupId}`, {
    name: SAMPLE.groupName,
    ownerUid: reader.uid,
    memberCount: 2,
    isPublic: false,
    planConfig: {
      version: 1,
      books: ['Genesis'],
      startRef: SAMPLE.todayReading,
      mode: 'chaptersPerDay',
      chaptersPerDay: 1,
      startDate: timestamp(utcMidnight(today)),
      endDate: null,
      weekdays: [1, 2, 3, 4, 5, 6, 7],
      bookBoundary: true,
      dayOverrides: {},
      revision: 0,
    },
  });
  await setDocument(`groups/${groupId}/members/${reader.uid}`, {
    uid: reader.uid,
    role: 'owner',
    name: reader.name,
    joinedAt: timestamp(today),
  });
  await setDocument(`groups/${groupId}/members/${samUid}`, {
    uid: samUid,
    role: 'member',
    name: SAMPLE.memberName,
    joinedAt: timestamp(today),
  });
  for (let i = 0; i < 7; i++) {
    const day = addDays(today, i);
    await setDocument(`groups/${groupId}/schedule/${dateKey(day)}`, {
      date: timestamp(utcMidnight(day)),
      chapters: [`Genesis ${i + 1}`],
    });
  }
  await setDocument(
    `groups/${groupId}/read_log/${dateKey(today)}/entries/${reader.uid}`,
    {
      uid: reader.uid,
      name: reader.name,
      dateId: dateKey(today),
      timestamp: timestamp(today),
    },
  );
}
