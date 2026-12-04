import { S3Event } from 'aws-lambda';
import { DynamoDBClient } from '@aws-sdk/client-dynamodb';
import { DynamoDBDocumentClient, PutCommand } from '@aws-sdk/lib-dynamodb';

const ddbClient = new DynamoDBClient({});
const docClient = DynamoDBDocumentClient.from(ddbClient);

const TABLE_NAME = process.env.TABLE_NAME!;

enum LogLevel {
    WARN = 'warn',
    ERROR = 'error',
    INFO = 'info'
}

/**
 * Writes a structured log entry to the console.
 *
 * @param message - Human-readable log message
 * @param level - Severity of the entry (defaults to INFO)
 * @param error - Optional error whose message is included in the entry
 */
const logger = (message: string, level: LogLevel = LogLevel.INFO, error?: Error): void => {
    console.log({
        level,
        message,
        ...(error && { error: error.message })
    });
};

/**
 * Inserts a metadata record for an uploaded file into DynamoDB.
 *
 * @param fileName - Name of the uploaded file
 * @param fileType - File extension, or 'unknown' if none
 * @param fileSize - Size of the file in bytes
 * @throws Re-throws the DynamoDB error after logging it
 */
const addToDynamo = async (fileName: string, fileType: string, fileSize: number): Promise<void> => {
    const command = new PutCommand({
        TableName: TABLE_NAME,
        Item: {
            fileName,
            fileType,
            fileSize,
            uploadedAt: new Date().toISOString()
        }
    });

    try {
        await docClient.send(command);
    } catch (error: unknown) {
        logger(`Failed to save metadata for file: ${fileName}`, LogLevel.ERROR, error as Error);
        throw error;
    }
};

/**
 * Lambda entry point.
 *
 * @param event - S3 event containing one or more records
 */
export const handler = async (event: S3Event): Promise<void> => {
    const records = event?.Records ?? [];

    if (records.length === 0) {
        logger('No files in event. Nothing to process.');
        return;
    }

    logger(`Processing ${records.length} file(s)`);

    const result = { success: 0, failed: 0 };

    for (const record of records) {
        // S3 event keys are URL-encoded (spaces arrive as '+').
        const encodedKey = record.s3.object.key;
        const decodedKey = decodeURIComponent(encodedKey.replace(/\+/g, ' '));
        const fileName = decodedKey.split('/').at(-1);

        if (!fileName) {
            logger(`Skipping record with empty file name: ${encodedKey}`, LogLevel.WARN);
            continue;
        }

        const fileType = fileName.includes('.') ? fileName.split('.').at(-1)! : 'unknown';

        try {
            await addToDynamo(fileName, fileType, record.s3.object.size);
            result.success += 1;
            logger(`Processed file: ${fileName}`);
        } catch {
            result.failed += 1;
        }
    }

    logger(`Finished processing ${records.length} file(s). Succeeded: ${result.success}, failed: ${result.failed}`);
};
